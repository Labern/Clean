// Engine: the whole exchange as text in, text out. These are the lines a person
// typing at the command line would see.

#include "ob/engine.hpp"

#include <catch2/catch_test_macros.hpp>

#include <initializer_list>
#include <string>
#include <string_view>

using namespace ob;

namespace
{

/// Feeds lines to an engine and returns everything it said.
std::string run(Engine& engine, std::initializer_list<std::string_view> lines)
{
    std::string out;
    for (const std::string_view line : lines)
    {
        engine.handle(line, out);
    }
    return out;
}

} // namespace

TEST_CASE("an unknown stock parses, and is then rejected by the exchange with a reason")
{
    Engine engine;
    const std::string out =
        run(engine, {"SYMBOL PEN 1", "DEPOSIT 1 GBP 100000", "BUY 1 1 NOPE 10 1000"});

    CHECK(out == "SYMBOL PEN 1\n"
                 "DEPOSITED 1 GBP 100000\n"
                 "REJECTED 1 1 UNKNOWN_SYMBOL\n");
}

TEST_CASE("a short session, exactly as it appears on the wire")
{
    Engine engine;
    const std::string out = run(engine, {
                                            "SYMBOL PEN 1",
                                            "DEPOSIT 1 GBP 1000000",
                                            "DEPOSIT 2 PEN 500",
                                            "SELL 1 2 PEN 100 1000",
                                            "SELL 2 2 PEN 100 1010",
                                            "BUY 3 1 PEN 150 1010",
                                            "BUY 4 1 PEN 100 990",
                                            "BOOK PEN",
                                            "CANCEL 4 1 PEN",
                                            "CANCEL 4 1 PEN",
                                            "ACCOUNT 1",
                                            "ACCOUNT 2",
                                            "nonsense",
                                        });

    CHECK(out == "SYMBOL PEN 1\n"
                 "DEPOSITED 1 GBP 1000000\n"
                 "DEPOSITED 2 PEN 500\n"
                 "ACCEPTED 1 2 PEN SELL 100 1000\n"
                 "ACCEPTED 2 2 PEN SELL 100 1010\n"
                 "ACCEPTED 3 1 PEN BUY 150 1010\n"
                 "TRADE PEN 1000 100 1 3 2 1 BUY\n"
                 "TRADE PEN 1010 50 2 3 2 1 BUY\n"
                 "ACCEPTED 4 1 PEN BUY 100 990\n"
                 "BOOK PEN LAST 1010 VOLUME 150 BIDS 990x100 ASKS 1010x50\n"
                 "CANCELLED 4 1 PEN 100 REQUESTED\n"
                 "CANCEL_REJECTED 4 1 UNKNOWN_ORDER\n"
                 "ACCOUNT 1 GBP 849500 0 PEN 150 0\n"
                 "ACCOUNT 2 GBP 150500 0 PEN 300 50\n"
                 "ERROR UNKNOWN_COMMAND nonsense\n");
}
