// The parser: untrusted lines in, well-formed commands or a named error out.

#include "ob/protocol.hpp"

#include <catch2/catch_test_macros.hpp>

#include <string>

using namespace ob;

namespace
{

Exchange with_pen()
{
    Exchange exchange;
    REQUIRE(exchange.add_symbol("PEN", 1).has_value());
    return exchange;
}

} // namespace

TEST_CASE("a limit buy is parsed field by field")
{
    const Exchange exchange = with_pen();

    const auto command = parse_command("BUY 7 3 PEN 100 10050", exchange);

    REQUIRE(command.has_value());
    const NewOrder& order = std::get<NewOrder>(*command);
    CHECK(order.id == 7);
    CHECK(order.account == 3);
    CHECK(order.symbol == 0);
    CHECK(order.side == Side::Buy);
    CHECK(order.quantity == 100);
    CHECK(order.price == 10050);
    CHECK(order.type == OrderType::Limit);
    CHECK(order.time_in_force == TimeInForce::GoodTillCancel);
}

TEST_CASE("MARKET in place of a price makes a market order")
{
    const Exchange exchange = with_pen();

    const auto command = parse_command("SELL 8 3 PEN 100 MARKET", exchange);

    const NewOrder& order = std::get<NewOrder>(*command);
    CHECK(order.side == Side::Sell);
    CHECK(order.type == OrderType::Market);
    CHECK(order.time_in_force == TimeInForce::ImmediateOrCancel);
}

TEST_CASE("IOC after the price makes the order immediate-or-cancel")
{
    const Exchange exchange = with_pen();

    const auto command = parse_command("BUY 9 3 PEN 100 10050 IOC", exchange);

    CHECK(std::get<NewOrder>(*command).time_in_force == TimeInForce::ImmediateOrCancel);
}

TEST_CASE("extra spaces and a trailing carriage return are ignored")
{
    const Exchange exchange = with_pen();

    CHECK(parse_command("  BUY   7 3  PEN 100 10050 \r", exchange).has_value());
}

TEST_CASE("the other commands parse")
{
    const Exchange exchange = with_pen();

    CHECK(std::holds_alternative<AddSymbol>(*parse_command("SYMBOL MIS 5", exchange)));
    CHECK(std::holds_alternative<CancelOrder>(*parse_command("CANCEL 7 3 PEN", exchange)));
    CHECK(std::holds_alternative<QueryAccount>(*parse_command("ACCOUNT 3", exchange)));
    CHECK(std::get<QueryBook>(*parse_command("BOOK PEN", exchange)).depth == 10);
    CHECK(std::get<QueryBook>(*parse_command("BOOK PEN 3", exchange)).depth == 3);

    const Deposit cash = std::get<Deposit>(*parse_command("DEPOSIT 3 GBP 500000", exchange));
    CHECK_FALSE(cash.symbol.has_value());
    const Deposit stock = std::get<Deposit>(*parse_command("DEPOSIT 3 PEN 200", exchange));
    CHECK(stock.symbol == SymbolId{0});
}

TEST_CASE("malformed lines are refused with the reason")
{
    const Exchange exchange = with_pen();

    CHECK(parse_command("", exchange).error() == ParseError::Empty);
    CHECK(parse_command("   ", exchange).error() == ParseError::Empty);
    CHECK(parse_command("HELLO 1 2 3", exchange).error() == ParseError::UnknownCommand);
    CHECK(parse_command("buy 7 3 PEN 100 10050", exchange).error() == ParseError::UnknownCommand);
    CHECK(parse_command("BUY 7 3 PEN 100", exchange).error() == ParseError::WrongFieldCount);
    CHECK(parse_command("BUY 7 3 PEN 100 10050 IOC extra", exchange).error() ==
          ParseError::WrongFieldCount);
    CHECK(parse_command("BUY 7 3 PEN 100 10050 FOK", exchange).error() == ParseError::BadKeyword);
}

TEST_CASE("numbers must be whole, in range, and nothing but digits")
{
    const Exchange exchange = with_pen();

    CHECK(parse_command("BUY seven 3 PEN 100 10050", exchange).error() == ParseError::BadNumber);
    CHECK(parse_command("BUY 7 3 PEN 1.5 10050", exchange).error() == ParseError::BadNumber);
    CHECK(parse_command("BUY 7 3 PEN 100 100.50", exchange).error() == ParseError::BadNumber);
    CHECK(parse_command("BUY 7 3 PEN 100x 10050", exchange).error() == ParseError::BadNumber);

    // A quantity is unsigned, so a negative one is not a number at all.
    CHECK(parse_command("BUY 7 3 PEN -100 10050", exchange).error() == ParseError::BadNumber);

    // Five billion does not fit in 32 bits.
    CHECK(parse_command("BUY 7 3 PEN 5000000000 10050", exchange).error() == ParseError::BadNumber);
}
