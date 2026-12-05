// Exchange: the checks before an order reaches the book, and the money afterwards.
//
// Lemon (account 1) starts with GBP 10,000.00 and no shares.
// Sol   (account 2) starts with no cash and 1,000 shares of PEN.
// All money is in pence: 1'000'000 is GBP 10,000.00.

#include "audit.h"
#include "orderbook/exchange.h"
#include "support.h"

#include <catch2/catch_test_macros.hpp>

#include <cstddef>
#include <optional>
#include <string>
#include <vector>

using namespace orderbook;
using namespace orderbook::test;

namespace
{

constexpr AccountId lemon = 1;
constexpr AccountId sol = 2;
constexpr SymbolId pen = 0;

Exchange open_exchange()
{
    Exchange exchange;
    REQUIRE(exchange.add_symbol("PEN", 5).has_value()); // prices in steps of 5p
    REQUIRE(exchange.deposit(Deposit{lemon, std::nullopt, 1'000'000}).has_value());
    REQUIRE(exchange.deposit(Deposit{sol, pen, 1'000}).has_value());
    return exchange;
}

Amount cash(const Exchange& exchange, AccountId id)
{
    return exchange.account(id)->cash().available();
}

Amount cash_reserved(const Exchange& exchange, AccountId id)
{
    return exchange.account(id)->cash().reserved();
}

Amount shares(const Exchange& exchange, AccountId id)
{
    const std::vector<Balance>& holdings = exchange.account(id)->holdings();
    return holdings.empty() ? 0 : holdings[pen].available();
}

Amount shares_reserved(const Exchange& exchange, AccountId id)
{
    const std::vector<Balance>& holdings = exchange.account(id)->holdings();
    return holdings.empty() ? 0 : holdings[pen].reserved();
}

} // namespace

// ---- Rejections: every reason an order is refused before it reaches the book ----

TEST_CASE("an order for a stock that is not listed is rejected")
{
    Exchange exchange = open_exchange();
    std::vector<Event> events;
    NewOrder order = limit(1, lemon, Side::Buy, 10, 1000);
    order.symbol = 7;

    const auto result = exchange.submit(order, events);

    REQUIRE_FALSE(result.has_value());
    CHECK(result.error() == RejectReason::UnknownSymbol);
    CHECK(events.empty());
}

TEST_CASE("an order from an account that does not exist is rejected")
{
    Exchange exchange = open_exchange();
    std::vector<Event> events;

    const auto result = exchange.submit(limit(1, 99, Side::Buy, 10, 1000), events);

    CHECK(result.error() == RejectReason::UnknownAccount);
}

TEST_CASE("an order for zero shares is rejected")
{
    Exchange exchange = open_exchange();
    std::vector<Event> events;

    const auto result = exchange.submit(limit(1, lemon, Side::Buy, 0, 1000), events);

    CHECK(result.error() == RejectReason::InvalidQuantity);
}

TEST_CASE("a limit price of zero or below is rejected")
{
    Exchange exchange = open_exchange();
    std::vector<Event> events;

    CHECK(exchange.submit(limit(1, lemon, Side::Buy, 10, 0), events).error() ==
          RejectReason::InvalidPrice);
    CHECK(exchange.submit(limit(2, lemon, Side::Buy, 10, -1000), events).error() ==
          RejectReason::InvalidPrice);
}

TEST_CASE("a price that is not a multiple of the tick size is rejected")
{
    Exchange exchange = open_exchange();
    std::vector<Event> events;

    CHECK(exchange.submit(limit(1, lemon, Side::Buy, 10, 1003), events).error() ==
          RejectReason::PriceOffTick);
    CHECK(exchange.submit(limit(2, lemon, Side::Buy, 10, 1005), events).has_value());
}

TEST_CASE("an order id is used once: the same or a lower id is rejected")
{
    Exchange exchange = open_exchange();
    std::vector<Event> events;
    REQUIRE(exchange.submit(limit(5, lemon, Side::Buy, 10, 1000), events).has_value());

    CHECK(exchange.submit(limit(5, lemon, Side::Buy, 10, 1000), events).error() ==
          RejectReason::DuplicateOrderId);
    CHECK(exchange.submit(limit(4, lemon, Side::Buy, 10, 1000), events).error() ==
          RejectReason::DuplicateOrderId);
    CHECK(exchange.submit(limit(6, lemon, Side::Buy, 10, 1000), events).has_value());
}

TEST_CASE("a buy the account cannot afford is rejected")
{
    Exchange exchange = open_exchange();
    std::vector<Event> events;

    // 1,001 shares at GBP 10.00 is GBP 10,010.00; Lemon has GBP 10,000.00.
    const auto result = exchange.submit(limit(1, lemon, Side::Buy, 1001, 1000), events);

    CHECK(result.error() == RejectReason::InsufficientFunds);
    CHECK(cash(exchange, lemon) == 1'000'000);
}

TEST_CASE("a sell of shares the account does not hold is rejected")
{
    Exchange exchange = open_exchange();
    std::vector<Event> events;

    CHECK(exchange.submit(limit(1, sol, Side::Sell, 1001, 1000), events).error() ==
          RejectReason::InsufficientShares);
    CHECK(exchange.submit(limit(2, lemon, Side::Sell, 1, 1000), events).error() ==
          RejectReason::InsufficientShares);
}

TEST_CASE("money already promised to a resting order cannot be promised again")
{
    Exchange exchange = open_exchange();
    std::vector<Event> events;
    REQUIRE(exchange.submit(limit(1, lemon, Side::Buy, 600, 1000), events).has_value());

    // GBP 6,000 is reserved; only GBP 4,000 is left for a GBP 5,000 order.
    CHECK(exchange.submit(limit(2, lemon, Side::Buy, 500, 1000), events).error() ==
          RejectReason::InsufficientFunds);
}

// ---- Reservations: what happens to money while an order waits ----

TEST_CASE("a resting buy reserves its full cost")
{
    Exchange exchange = open_exchange();
    std::vector<Event> events;

    const auto status = exchange.submit(limit(1, lemon, Side::Buy, 100, 1000), events);

    CHECK(status == OrderStatus::New);
    CHECK(only<OrderAccepted>(events).size() == 1);
    CHECK(cash(exchange, lemon) == 900'000);
    CHECK(cash_reserved(exchange, lemon) == 100'000);
}

TEST_CASE("a resting sell reserves its shares")
{
    Exchange exchange = open_exchange();
    std::vector<Event> events;

    REQUIRE(exchange.submit(limit(1, sol, Side::Sell, 300, 1000), events).has_value());

    CHECK(shares(exchange, sol) == 700);
    CHECK(shares_reserved(exchange, sol) == 300);
}

TEST_CASE("cancelling an order releases everything it reserved")
{
    Exchange exchange = open_exchange();
    std::vector<Event> events;
    REQUIRE(exchange.submit(limit(1, lemon, Side::Buy, 100, 1000), events).has_value());

    REQUIRE(exchange.cancel(CancelOrder{1, lemon, pen}, events).has_value());

    CHECK(cash(exchange, lemon) == 1'000'000);
    CHECK(cash_reserved(exchange, lemon) == 0);
    CHECK(only<OrderCancelled>(events).size() == 1);
}

TEST_CASE("only the owner can cancel an order")
{
    Exchange exchange = open_exchange();
    std::vector<Event> events;
    REQUIRE(exchange.submit(limit(1, lemon, Side::Buy, 100, 1000), events).has_value());

    CHECK(exchange.cancel(CancelOrder{1, sol, pen}, events).error() == RejectReason::UnknownOrder);
    CHECK(exchange.cancel(CancelOrder{42, lemon, pen}, events).error() ==
          RejectReason::UnknownOrder);
    CHECK(cash_reserved(exchange, lemon) == 100'000); // still resting
}

// ---- Settlement: what happens to money when orders trade ----

TEST_CASE("a trade moves cash to the seller and shares to the buyer")
{
    Exchange exchange = open_exchange();
    std::vector<Event> events;
    REQUIRE(exchange.submit(limit(1, sol, Side::Sell, 100, 1000), events).has_value());

    const auto status = exchange.submit(limit(2, lemon, Side::Buy, 100, 1000), events);

    CHECK(status == OrderStatus::Filled);
    CHECK(cash(exchange, lemon) == 900'000);
    CHECK(shares(exchange, lemon) == 100);
    CHECK(cash(exchange, sol) == 100'000);
    CHECK(shares(exchange, sol) == 900);
    CHECK(cash_reserved(exchange, lemon) == 0);
    CHECK(shares_reserved(exchange, sol) == 0);
}

TEST_CASE("price improvement: a buyer who trades below their limit gets the difference back")
{
    Exchange exchange = open_exchange();
    std::vector<Event> events;
    REQUIRE(exchange.submit(limit(1, sol, Side::Sell, 100, 1000), events).has_value());

    // Lemon would pay GBP 12.00. The ask was GBP 10.00. Lemon pays GBP 10.00.
    REQUIRE(exchange.submit(limit(2, lemon, Side::Buy, 100, 1200), events).has_value());

    CHECK(cash(exchange, lemon) == 900'000);
    CHECK(cash_reserved(exchange, lemon) == 0);
}

TEST_CASE("a partly filled buy keeps only what the resting remainder needs")
{
    Exchange exchange = open_exchange();
    std::vector<Event> events;
    REQUIRE(exchange.submit(limit(1, sol, Side::Sell, 40, 1000), events).has_value());

    const auto status = exchange.submit(limit(2, lemon, Side::Buy, 100, 1200), events);

    CHECK(status == OrderStatus::PartiallyFilled);
    CHECK(shares(exchange, lemon) == 40);
    CHECK(cash_reserved(exchange, lemon) == 60 * 1200); // 60 still waiting at GBP 12.00
    CHECK(cash(exchange, lemon) == 1'000'000 - 40 * 1000 - 60 * 1200);
}

TEST_CASE("a market buy pays what the book charges and keeps nothing reserved")
{
    Exchange exchange = open_exchange();
    std::vector<Event> events;
    REQUIRE(exchange.submit(limit(1, sol, Side::Sell, 100, 1000), events).has_value());
    REQUIRE(exchange.submit(limit(2, sol, Side::Sell, 100, 1100), events).has_value());

    const auto status = exchange.submit(market(3, lemon, Side::Buy, 150), events);

    CHECK(status == OrderStatus::Filled);
    CHECK(cash(exchange, lemon) == 1'000'000 - (100 * 1000 + 50 * 1100));
    CHECK(cash_reserved(exchange, lemon) == 0);
    CHECK(shares(exchange, lemon) == 150);
}

TEST_CASE("a market buy that costs more than the account holds is rejected whole")
{
    Exchange exchange = open_exchange();
    std::vector<Event> events;
    REQUIRE(exchange.submit(limit(1, sol, Side::Sell, 1000, 2000), events).has_value());

    // 1,000 shares at GBP 20.00 is GBP 20,000.00.
    CHECK(exchange.submit(market(2, lemon, Side::Buy, 1000), events).error() ==
          RejectReason::InsufficientFunds);
    CHECK(shares(exchange, lemon) == 0);
}

TEST_CASE("a market sell into an empty book is cancelled and the shares come back")
{
    Exchange exchange = open_exchange();
    std::vector<Event> events;

    const auto status = exchange.submit(market(1, sol, Side::Sell, 100), events);

    CHECK(status == OrderStatus::Cancelled);
    CHECK(shares(exchange, sol) == 1000);
    CHECK(shares_reserved(exchange, sol) == 0);
}

TEST_CASE("an immediate-or-cancel remainder is released, not left reserved")
{
    Exchange exchange = open_exchange();
    std::vector<Event> events;
    REQUIRE(exchange.submit(limit(1, sol, Side::Sell, 40, 1000), events).has_value());

    REQUIRE(
        exchange
            .submit(limit(2, lemon, Side::Buy, 100, 1000, TimeInForce::ImmediateOrCancel), events)
            .has_value());

    CHECK(cash(exchange, lemon) == 1'000'000 - 40 * 1000);
    CHECK(cash_reserved(exchange, lemon) == 0);
}

// ---- Listing and deposits ----

TEST_CASE("a stock can be listed once")
{
    Exchange exchange = open_exchange();

    CHECK(exchange.add_symbol("PEN", 1).error() == RejectReason::DuplicateSymbol);
    CHECK(exchange.add_symbol("MIS", 0).error() == RejectReason::InvalidPrice);
    CHECK(exchange.add_symbol("MIS", 1) == SymbolId{1});
    CHECK(exchange.find_symbol("MIS") == SymbolId{1});
    CHECK_FALSE(exchange.find_symbol("XXX").has_value());
}

// Hidden by the dot in its tag, because it takes several seconds: add_symbol looks
// for the name among the stocks already listed, so listing 65,535 of them is slow.
// Run it by its tag:  ./build/orderbook_tests "[.slow]"
TEST_CASE("there is room for 65,535 stocks, and one more is refused", "[.slow]")
{
    Exchange exchange;
    for (std::size_t i = 0; i < invalid_symbol; ++i)
    {
        REQUIRE(exchange.add_symbol("S" + std::to_string(i), 1).has_value());
    }

    CHECK(exchange.add_symbol("LAST", 1).error() == RejectReason::TooManySymbols);
}

TEST_CASE("a deposit must be positive and for a listed stock")
{
    Exchange exchange = open_exchange();

    CHECK(exchange.deposit(Deposit{lemon, std::nullopt, 0}).error() == RejectReason::InvalidAmount);
    CHECK(exchange.deposit(Deposit{lemon, std::nullopt, -5}).error() ==
          RejectReason::InvalidAmount);
    CHECK(exchange.deposit(Deposit{lemon, SymbolId{9}, 10}).error() == RejectReason::UnknownSymbol);
}

TEST_CASE("the total supply of an asset is capped, so no balance can ever overflow")
{
    Exchange exchange = open_exchange();

    // Lemon already holds 1,000,000 pence, so the whole limit no longer fits.
    CHECK(exchange.deposit(Deposit{lemon, std::nullopt, max_supply}).error() ==
          RejectReason::InvalidAmount);
    CHECK(exchange.deposit(Deposit{lemon, std::nullopt, max_supply - 1'000'000}).has_value());
    CHECK(exchange.deposit(Deposit{sol, std::nullopt, 1}).error() == RejectReason::InvalidAmount);

    // Each stock has its own limit.
    CHECK(exchange.deposit(Deposit{sol, pen, max_supply - 1'000}).has_value());
    CHECK(exchange.deposit(Deposit{lemon, pen, 1}).error() == RejectReason::InvalidAmount);
}

TEST_CASE("each stock has its own book: an order in one never trades in another")
{
    Exchange exchange = open_exchange();
    REQUIRE(exchange.add_symbol("MIS", 1).has_value());
    REQUIRE(exchange.deposit(Deposit{sol, SymbolId{1}, 500}).has_value());
    std::vector<Event> events;

    NewOrder sell_mis = limit(1, sol, Side::Sell, 100, 1000);
    sell_mis.symbol = 1;
    REQUIRE(exchange.submit(sell_mis, events).has_value());
    REQUIRE(exchange.submit(limit(2, lemon, Side::Buy, 100, 1000), events).has_value()); // PEN

    CHECK(only<Trade>(events).empty());
    CHECK(exchange.symbol(0)->book.bids().size() == 1);
    CHECK(exchange.symbol(1)->book.asks().size() == 1);
}

// ---- The audit ----

TEST_CASE("after every step, the books balance to the penny")
{
    Exchange exchange = open_exchange();
    std::vector<Event> events;
    const Audit start = audit(exchange);

    const auto still_balanced = [&]
    {
        const Audit now = audit(exchange);
        return now.balanced() && now.cash == start.cash && now.shares == start.shares;
    };

    REQUIRE(exchange.submit(limit(1, sol, Side::Sell, 300, 1000), events).has_value());
    CHECK(still_balanced());
    REQUIRE(exchange.submit(limit(2, lemon, Side::Buy, 100, 1200), events).has_value());
    CHECK(still_balanced());
    REQUIRE(exchange.submit(limit(3, lemon, Side::Buy, 400, 995), events).has_value());
    CHECK(still_balanced());
    REQUIRE(exchange.submit(market(4, sol, Side::Sell, 250), events).has_value());
    CHECK(still_balanced());
    REQUIRE(exchange.cancel(CancelOrder{3, lemon, pen}, events).has_value());
    CHECK(still_balanced());
    REQUIRE(exchange.cancel(CancelOrder{1, sol, pen}, events).has_value());
    CHECK(still_balanced());

    CHECK(audit(exchange).cash_reserved == 0);
}
