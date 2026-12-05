#include "orderbook/engine.h"
#include "orderbook/journal.h"
#include "orderbook/log.h"

#include <csignal>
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
                 "Prices and cash are in pounds: 10.05. Quantities are whole shares.\n";
}

/// Ctrl-C or `kill`: close standard input, so the read loop sees end-of-file and the
/// program leaves through its normal exit path. A signal handler may only call a
/// short list of "async-signal-safe" functions; close() is on that list, and almost
/// nothing else is (not iostreams, not new, not locks).
extern "C" void stop_reading(int /*signal*/)
{
    ::close(STDIN_FILENO);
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
            std::cout << out << std::flush;
            out.clear();
        }
    }

    if (journal.has_value())
    {
        journal->flush();
    }
    std::cout << out << std::flush;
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
