#include "orderbook/engine.h"
#include "orderbook/journal.h"
#include "orderbook/log.h"

#include <algorithm>
#include <array>
#include <csignal>
#include <cstddef>
#include <cstdlib>
#include <exception>
#include <filesystem>
#include <format>
#include <fstream>
#include <iostream>
#include <optional>
#include <stdexcept>
#include <string>
#include <string_view>

#include <unistd.h>

namespace
{

/// Output is held back until this much has built up or the input goes quiet.
constexpr std::size_t max_pending_output = 64 * 1024;

/// What a terminal reads as an instruction and not as text. Each starts with the
/// escape character, number 27, written \033. "1" is bold, "2" is dim, 31 to 36 are
/// colours, and "0" puts everything back to normal.
constexpr std::string_view green = "\033[1;32m";
constexpr std::string_view red = "\033[1;31m";
constexpr std::string_view yellow = "\033[1;33m";
constexpr std::string_view cyan = "\033[1;36m";
constexpr std::string_view bold = "\033[1m";
constexpr std::string_view dim = "\033[2m";
constexpr std::string_view normal = "\033[0m";

/// How one kind of event is shown to a person: in which colour, and with what
/// words underneath to say what happened and what each field is.
struct Presentation
{
    std::string_view event; ///< The first word of the line.
    std::string_view colour;
    std::string_view meaning;
};

// Green: it happened as asked. Red: it was refused. Yellow: an order left the book
// without trading. Cyan: a trade.
constexpr std::array<Presentation, 10> presentations{{
    {"SYMBOL", green, "listed: a new stock, and the step its prices move in"},
    {"DEPOSITED", green, "added: to this account, of this asset, this amount"},
    {"ACCEPTED", green, "the order is in: order id, account, stock, side, shares, price"},
    {"REJECTED", red, "the order was refused: order id, account, and why"},
    {"TRADE", cyan,
     "a trade: stock, price, shares, maker's order, taker's order, maker's account, "
     "taker's account, taker's side"},
    {"CANCELLED", yellow, "an order left the book: order id, account, stock, shares left, why"},
    {"CANCEL_REJECTED", red, "nothing was cancelled: order id, account, and why"},
    {"BOOK", bold, "the book: last price, shares traded, then bids and asks as price x shares"},
    {"ACCOUNT", bold, "the account: for each asset, what is available, then what is reserved"},
    {"ERROR", red, "not a command: why, then the line as it was typed"},
}};

struct Options
{
    std::filesystem::path journal; ///< Empty means keep nothing: state dies with the process.
    bool quiet = false;
    bool help = false;
};

Options parse_options(int argc, char** argv)
{
    Options options;
    for (int i = 1; i < argc; ++i)
    {
        const std::string_view argument = argv[i];
        if (argument == "--help" || argument == "-h")
        {
            options.help = true;
        }
        else if (argument == "--quiet")
        {
            options.quiet = true;
        }
        else if (argument == "--journal" && i + 1 < argc)
        {
            ++i;
            options.journal = argv[i];
        }
        else
        {
            throw std::invalid_argument(std::format("unknown or incomplete option: {}", argument));
        }
    }
    return options;
}

void print_usage()
{
    std::cout << "usage: orderbook [--journal FILE] [--quiet]\n"
                 "\n"
                 "Reads one command per line on standard input and writes one event per\n"
                 "line on standard output. With --journal, every command that changes\n"
                 "state is saved to FILE, and FILE is replayed on the next start.\n"
                 "\n"
                 "  SYMBOL  <name> <tick_size>\n"
                 "  DEPOSIT <account> <GBP | symbol> <amount>\n"
                 "  BUY     <order_id> <account> <symbol> <quantity> <price | MARKET> [IOC]\n"
                 "  SELL    <order_id> <account> <symbol> <quantity> <price | MARKET> [IOC]\n"
                 "  CANCEL  <order_id> <account> <symbol>\n"
                 "  BOOK    <symbol> [depth]\n"
                 "  ACCOUNT <account>\n"
                 "\n"
                 "Prices and cash are in pounds: 10.05. Quantities are whole shares.\n"
                 "\n"
                 "At a terminal, each answer is shown in colour with a line under it saying\n"
                 "what it means. Sent to a program or a file, the answers are bare lines.\n";
}

/// Ctrl-C or `kill`: close standard input, so the read loop sees end-of-file and the
/// program leaves through its normal exit path. A signal handler may only call a
/// short list of "async-signal-safe" functions; close() is on that list, and almost
/// nothing else is (not iostreams, not new, not locks).
extern "C" void stop_reading(int /*signal*/)
{
    ::close(STDIN_FILENO);
}

/// Prints the exchange's answer for a person to read: each event in bold and in its
/// colour, and under it, dimmed, what it means.
void show(std::string_view events)
{
    std::size_t start = 0;
    while (start < events.size())
    {
        const std::size_t end = std::min(events.find('\n', start), events.size());
        const std::string_view line = events.substr(start, end - start);
        const std::string_view word = line.substr(0, line.find(' '));

        const auto found =
            std::find_if(presentations.begin(), presentations.end(),
                         [word](const Presentation& shown) { return shown.event == word; });
        if (found != presentations.end())
        {
            std::cout << found->colour << line << normal << '\n'
                      << dim << "  " << found->meaning << normal << '\n';
        }
        else
        {
            std::cout << bold << line << normal << '\n';
        }
        start = end + 1;
    }
}

/// Sends what the exchange has to say, and empties the buffer. A person at a
/// terminal gets colour and an explanation. A pipe or a file gets the bare events:
/// a program reading them wants the events and nothing else.
void send(std::string& out, bool to_terminal)
{
    if (out.empty())
    {
        return;
    }
    if (to_terminal)
    {
        show(out);
    }
    else
    {
        std::cout << out;
    }
    std::cout << std::flush;
    out.clear();
}

void run(const Options& options)
{
    orderbook::Engine engine;
    std::optional<orderbook::Journal> journal;

    if (!options.journal.empty())
    {
        if (std::ifstream saved{options.journal})
        {
            const std::size_t count = engine.replay(saved);
            orderbook::write_log(
                orderbook::LogLevel::Info,
                std::format("replayed {} commands from {}", count, options.journal.string()));
        }
        journal.emplace(options.journal);
        engine.attach(*journal);
    }

    std::signal(SIGINT, stop_reading);
    std::signal(SIGTERM, stop_reading);

    // Is a person watching, or is another program reading? isatty() answers for
    // one stream: true if standard output is a terminal, false if it is a pipe or
    // a file.
    const bool to_terminal = ::isatty(STDOUT_FILENO) == 1;

    std::string line;
    std::string out;
    std::size_t handled = 0;

    while (std::getline(std::cin, line))
    {
        engine.handle(line, out);
        ++handled;

        // Under load, lines arrive faster than we answer, and in_avail() says more
        // are already waiting: keep going and answer them in one write. When the
        // input goes quiet, send everything. The journal is flushed first, so no
        // one is ever told about a trade the exchange could forget.
        if (std::cin.rdbuf()->in_avail() <= 0 || out.size() >= max_pending_output)
        {
            if (journal.has_value())
            {
                journal->flush();
            }
            send(out, to_terminal);
        }
    }

    if (journal.has_value())
    {
        journal->flush();
    }
    send(out, to_terminal);
    orderbook::write_log(orderbook::LogLevel::Info,
                         std::format("input closed after {} commands; shut down cleanly", handled));
}

} // namespace

int main(int argc, char** argv)
{
    // Exceptions are for what should not happen and cannot be handled where it
    // happens: a journal that will not open, a disk that is full. They all end up
    // here, in one place, and the process exits with a message and a failure code.
    try
    {
        const Options options = parse_options(argc, argv);
        if (options.help)
        {
            print_usage();
            return EXIT_SUCCESS;
        }
        if (options.quiet)
        {
            orderbook::set_log_level(orderbook::LogLevel::Warning);
        }

        // We never mix C stdio with iostreams, so let iostreams buffer on their own.
        std::ios::sync_with_stdio(false);
        std::cin.tie(nullptr);

        run(options);
        return EXIT_SUCCESS;
    }
    catch (const std::exception& error)
    {
        orderbook::write_log(orderbook::LogLevel::Error, error.what());
        return EXIT_FAILURE;
    }
}
