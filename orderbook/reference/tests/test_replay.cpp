// Replay: the journal alone is enough to rebuild the exchange, exactly.

#include "orderbook/engine.h"
#include "orderbook/journal.h"
#include "orderbook/protocol.h"

#include <catch2/catch_test_macros.hpp>

#include <filesystem>
#include <fstream>
#include <iterator>
#include <random>
#include <sstream>
#include <stdexcept>
#include <string>
#include <vector>

using namespace orderbook;

namespace
{

/// A few thousand lines of believable trading, the same every run: three stocks,
/// eight accounts, limit and market orders around a steady price, and cancels.
/// Some orders are deliberately bad, because rejections must replay too.
std::vector<std::string> random_session(std::size_t orders)
{
    std::mt19937 random{20261205}; // fixed seed: every run sees the same session
    std::vector<std::string> lines{"SYMBOL PEN 0.01", "SYMBOL MIS 0.05", "SYMBOL RAN 0.01"};
    const std::vector<std::string> names{"PEN", "MIS", "RAN"};

    for (int account = 1; account <= 8; ++account)
    {
        lines.push_back("DEPOSIT " + std::to_string(account) + " GBP 5000000.00");
        for (const std::string& name : names)
        {
            lines.push_back("DEPOSIT " + std::to_string(account) + " " + name + " 100000");
        }
    }

    const auto pick = [&random](int low, int high)
    { return std::uniform_int_distribution<int>{low, high}(random); };

    for (std::size_t id = 1; id <= orders; ++id)
    {
        const std::string account = std::to_string(pick(1, 9)); // 9 does not exist
        const std::string& name = names[static_cast<std::size_t>(pick(0, 2))];
        const std::string side = pick(0, 1) == 0 ? "BUY" : "SELL";
        const int kind = pick(1, 100);

        std::ostringstream line;
        if (kind <= 15 && id > 20)
        {
            line << "CANCEL " << pick(1, static_cast<int>(id)) << ' ' << account << ' ' << name;
        }
        else if (kind <= 25)
        {
            line << side << ' ' << id << ' ' << account << ' ' << name << ' ' << pick(1, 500)
                 << " MARKET";
        }
        else
        {
            line << side << ' ' << id << ' ' << account << ' ' << name << ' ' << pick(0, 400) << ' '
                 << format_money(pick(950, 1050) * 5);
        }
        lines.push_back(line.str());
    }
    return lines;
}

/// Everything observable about an engine, as text: every book and every account.
std::string snapshot(Engine& engine)
{
    std::string out;
    for (const Symbol& symbol : engine.exchange().symbols())
    {
        engine.handle("BOOK " + symbol.name + " 100000", out);
    }
    for (int account = 1; account <= 8; ++account)
    {
        engine.handle("ACCOUNT " + std::to_string(account), out);
    }
    return out;
}

} // namespace

TEST_CASE("replaying the journal rebuilds the exact state of the exchange")
{
    const std::filesystem::path path =
        std::filesystem::temp_directory_path() / "orderbook_replay_test.journal";
    std::filesystem::remove(path);

    // 1. Run a live session, journalling as we go.
    std::string live_output;
    std::string live_state;
    {
        Engine live;
        Journal journal{path};
        live.attach(journal);
        for (const std::string& line : random_session(5000))
        {
            live.handle(line, live_output);
        }
        journal.flush();
        live_state = snapshot(live);
    } // the live engine is gone; only the file remains

    // 2. Start from nothing and replay the file.
    Engine rebuilt;
    std::ifstream saved{path};
    REQUIRE(saved.is_open());
    const std::size_t replayed = rebuilt.replay(saved);

    // 3. Same books, same balances, to the last share and penny.
    CHECK(replayed > 5000);
    CHECK(snapshot(rebuilt) == live_state);
    CHECK(live_output.find("TRADE") != std::string::npos); // the session really traded

    std::filesystem::remove(path);
}

TEST_CASE("the same commands always produce the same events, byte for byte")
{
    const std::vector<std::string> session = random_session(5000);

    std::string first;
    std::string second;
    Engine a;
    Engine b;
    for (const std::string& line : session)
    {
        a.handle(line, first);
        b.handle(line, second);
    }

    CHECK(first == second);
    CHECK(first.find("REJECTED") != std::string::npos); // bad orders were in the mix
}

TEST_CASE("queries are not journalled; everything else is, including rejected orders")
{
    const std::filesystem::path path =
        std::filesystem::temp_directory_path() / "orderbook_journal_test.journal";
    std::filesystem::remove(path);

    {
        Engine engine;
        Journal journal{path};
        engine.attach(journal);
        std::string out;
        engine.handle("SYMBOL PEN 0.01", out);
        engine.handle("BOOK PEN", out);
        engine.handle("BUY 1 99 PEN 10 10.00", out); // rejected: no such account
        engine.handle("ACCOUNT 1", out);
        engine.handle("not a command", out);
        journal.flush();
    }

    std::ifstream saved{path};
    const std::string contents{std::istreambuf_iterator<char>{saved},
                               std::istreambuf_iterator<char>{}};
    CHECK(contents == "SYMBOL PEN 0.01\nBUY 1 99 PEN 10 10.00\n");

    std::filesystem::remove(path);
}

TEST_CASE("a journal that cannot be opened is an exception, not a silent failure")
{
    CHECK_THROWS_AS(Journal{"/no/such/directory/orderbook.journal"}, std::runtime_error);
}
