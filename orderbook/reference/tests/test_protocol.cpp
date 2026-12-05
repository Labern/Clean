// The parser: untrusted lines in, well-formed commands or a named error out.

#include "orderbook/protocol.h"

#include <catch2/catch_test_macros.hpp>

#include <initializer_list>
#include <string>
#include <string_view>
#include <variant>

using namespace orderbook;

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

    const auto command = parse_command("BUY 7 3 PEN 100 100.50", exchange);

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

    const auto command = parse_command("BUY 9 3 PEN 100 100.50 IOC", exchange);

    CHECK(std::get<NewOrder>(*command).time_in_force == TimeInForce::ImmediateOrCancel);
}

TEST_CASE("extra spaces and a trailing carriage return are ignored")
{
    const Exchange exchange = with_pen();

    CHECK(parse_command("  BUY   7 3  PEN 100 100.50 \r", exchange).has_value());
}

TEST_CASE("the other commands parse")
{
    const Exchange exchange = with_pen();

    CHECK(std::holds_alternative<AddSymbol>(*parse_command("SYMBOL MIS 0.05", exchange)));
    CHECK(std::holds_alternative<CancelOrder>(*parse_command("CANCEL 7 3 PEN", exchange)));
    CHECK(std::holds_alternative<QueryAccount>(*parse_command("ACCOUNT 3", exchange)));
    CHECK(std::get<QueryBook>(*parse_command("BOOK PEN", exchange)).depth == 10);
    CHECK(std::get<QueryBook>(*parse_command("BOOK PEN 3", exchange)).depth == 3);

    const Deposit cash = std::get<Deposit>(*parse_command("DEPOSIT 3 GBP 5000.00", exchange));
    CHECK_FALSE(cash.symbol.has_value());
    CHECK(cash.amount == 500'000); // pounds on the wire, pence inside
    const Deposit stock = std::get<Deposit>(*parse_command("DEPOSIT 3 PEN 200", exchange));
    CHECK(stock.symbol == SymbolId{0});
}

TEST_CASE("malformed lines are refused with the reason")
{
    const Exchange exchange = with_pen();

    CHECK(parse_command("", exchange).error() == ParseError::Empty);
    CHECK(parse_command("   ", exchange).error() == ParseError::Empty);
    CHECK(parse_command("HELLO 1 2 3", exchange).error() == ParseError::UnknownCommand);
    CHECK(parse_command("buy 7 3 PEN 100 100.50", exchange).error() == ParseError::UnknownCommand);
    CHECK(parse_command("BUY 7 3 PEN 100", exchange).error() == ParseError::WrongFieldCount);
    CHECK(parse_command("BUY 7 3 PEN 100 100.50 IOC extra", exchange).error() ==
          ParseError::WrongFieldCount);
    CHECK(parse_command("BUY 7 3 PEN 100 100.50 FOK", exchange).error() == ParseError::BadKeyword);
}

TEST_CASE("numbers must be whole, in range, and nothing but digits")
{
    const Exchange exchange = with_pen();

    CHECK(parse_command("BUY seven 3 PEN 100 100.50", exchange).error() == ParseError::BadNumber);
    CHECK(parse_command("BUY 7 3 PEN 1.5 100.50", exchange).error() == ParseError::BadNumber);
    CHECK(parse_command("BUY 7 3 PEN 100 100.505", exchange).error() == ParseError::BadNumber);
    CHECK(parse_command("BUY 7 3 PEN 100x 100.50", exchange).error() == ParseError::BadNumber);

    // A quantity is unsigned, so a negative one is not a number at all.
    CHECK(parse_command("BUY 7 3 PEN -100 100.50", exchange).error() == ParseError::BadNumber);

    // Five billion does not fit in 32 bits.
    CHECK(parse_command("BUY 7 3 PEN 5000000000 100.50", exchange).error() ==
          ParseError::BadNumber);
}

TEST_CASE("money is written in pounds and held in whole pence")
{
    const Exchange exchange = with_pen();
    const auto price_of = [&](std::string_view text)
    {
        return std::get<NewOrder>(*parse_command("BUY 1 1 PEN 1 " + std::string{text}, exchange))
            .price;
    };

    CHECK(price_of("10.05") == 1005);
    CHECK(price_of("10.5") == 1050); // fifty pence, not five
    CHECK(price_of("10") == 1000);
    CHECK(price_of("0.01") == 1);
    CHECK(price_of("12345.67") == 1234567);
}

TEST_CASE("money that is not exactly pounds and pence is refused, never rounded")
{
    const Exchange exchange = with_pen();

    for (const std::string_view bad : {"10.005", "10.", ".50", "-10.00", "+10", "10,00", "1e3",
                                       "ten", "10.0.0", "99999999999999999999"})
    {
        INFO("price written as: " << bad);
        CHECK(parse_command("BUY 1 1 PEN 1 " + std::string{bad}, exchange).error() ==
              ParseError::BadNumber);
    }
}

TEST_CASE("pence are written back as pounds")
{
    CHECK(format_money(1005) == "10.05");
    CHECK(format_money(1000) == "10.00");
    CHECK(format_money(5) == "0.05");
    CHECK(format_money(0) == "0.00");
    CHECK(format_money(123456789) == "1234567.89");
}
