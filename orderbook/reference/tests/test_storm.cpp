// Storms: the exchange under the kind of order flow that breaks real markets.
//
// Each scenario throws thousands of orders at the exchange. Three of them audit it
// after every single order; the storm of quotes audits it once, at the end. The audit
// must never fail: no money or shares created or destroyed, every reserved pound and
// share backed by a resting order, no crossed book.

#include "audit.h"
#include "orderbook/exchange.h"
#include "support.h"

#include <catch2/catch_test_macros.hpp>

#include <optional>
#include <random>
#include <vector>

using namespace orderbook;
using namespace orderbook::test;

namespace
{

constexpr SymbolId stock = 0;
constexpr AccountId accounts = 20;

Exchange funded_exchange()
{
    Exchange exchange;
    REQUIRE(exchange.add_symbol("PEN", 1).has_value());
    for (AccountId id = 1; id <= accounts; ++id)
    {
        REQUIRE(exchange.deposit(Deposit{id, std::nullopt, 10'000'000'000}).has_value());
        REQUIRE(exchange.deposit(Deposit{id, stock, 1'000'000}).has_value());
    }
    return exchange;
}

/// Runs orders made by `next_order` and audits after each one.
template <typename MakeOrder>
void run_storm(Exchange& exchange, OrderId& id, int orders, MakeOrder next_order)
{
    const Audit start = audit(exchange);
    std::vector<Event> events;

    for (int i = 0; i < orders; ++i)
    {
        events.clear();
        const NewOrder order = next_order(++id);
        (void)exchange.submit(order, events); // rejections are part of the storm

        const Audit now = audit(exchange);
        REQUIRE(now.balanced());
        REQUIRE(now.cash == start.cash);
        REQUIRE(now.shares == start.shares);
    }
}

} // namespace

TEST_CASE("an ordinary day: random two-sided flow around a steady price")
{
    Exchange exchange = funded_exchange();
    std::mt19937 random{1};
    OrderId id = 0;

    run_storm(exchange, id, 20'000,
              [&](OrderId next)
              {
                  const auto account =
                      std::uniform_int_distribution<AccountId>{1, accounts}(random);
                  const Side side = random() % 2 == 0 ? Side::Buy : Side::Sell;
                  const auto quantity = std::uniform_int_distribution<Quantity>{1, 500}(random);
                  const auto price = std::uniform_int_distribution<Price>{9'900, 10'100}(random);
                  return random() % 10 == 0 ? market(next, account, side, quantity)
                                            : limit(next, account, side, quantity, price);
              });

    CHECK(exchange.symbol(stock)->book.volume() > 0);
}

TEST_CASE("a flash crash: buyers vanish and one seller keeps hitting the bid")
{
    // 6 May 2010, in miniature. A single large sell programme works its way down
    // the book while the usual buyers step back, and the price falls through
    // levels that would normally hold.
    Exchange exchange = funded_exchange();
    std::mt19937 random{2};
    OrderId id = 0;

    // A normal book first: bids from 9,999 down to 9,000.
    run_storm(exchange, id, 2'000,
              [&](OrderId next)
              {
                  const auto account =
                      std::uniform_int_distribution<AccountId>{2, accounts}(random);
                  const auto price = std::uniform_int_distribution<Price>{9'000, 9'999}(random);
                  return limit(next, account, Side::Buy, 100, price);
              });
    const Price before = exchange.symbol(stock)->book.bids().begin()->first;

    // The crash: account 1 sells at market, again and again, with no new buyers.
    run_storm(exchange, id, 500, [&](OrderId next) { return market(next, 1, Side::Sell, 300); });

    const OrderBook& book = exchange.symbol(stock)->book;
    REQUIRE(book.last_price().has_value());
    CHECK(*book.last_price() < before - 500); // more than 5% down
    CHECK(book.volume() == 150'000);

    // Recovery: buyers return, the book fills again, trading carries on.
    run_storm(exchange, id, 2'000,
              [&](OrderId next)
              {
                  const auto account =
                      std::uniform_int_distribution<AccountId>{2, accounts}(random);
                  const Side side = random() % 2 == 0 ? Side::Buy : Side::Sell;
                  const auto price = std::uniform_int_distribution<Price>{9'600, 9'800}(random);
                  return limit(next, account, side, 100, price);
              });
    CHECK(book.volume() > 150'000);
}

TEST_CASE("a squeeze: buyers chase a thin book upwards")
{
    // January 2021, in miniature. Few shares are offered, each a little dearer
    // than the last, and buyers pay whatever is asked.
    Exchange exchange = funded_exchange();
    std::mt19937 random{3};
    OrderId id = 0;

    run_storm(exchange, id, 1'000,
              [&](OrderId next)
              {
                  const auto account =
                      std::uniform_int_distribution<AccountId>{2, accounts}(random);
                  const auto price = std::uniform_int_distribution<Price>{10'000, 20'000}(random);
                  return limit(next, account, Side::Sell, 20, price);
              });

    run_storm(exchange, id, 800, [&](OrderId next) { return market(next, 1, Side::Buy, 20); });

    const OrderBook& book = exchange.symbol(stock)->book;
    REQUIRE(book.last_price().has_value());
    CHECK(*book.last_price() > 17'000); // most of the way up a thin book
}

TEST_CASE("a quote storm: orders placed and cancelled far faster than they trade")
{
    Exchange exchange = funded_exchange();
    std::mt19937 random{4};
    std::vector<Event> events;
    const Audit start = audit(exchange);

    for (OrderId id = 1; id <= 20'000; ++id)
    {
        const auto account = std::uniform_int_distribution<AccountId>{1, accounts}(random);
        const Side side = random() % 2 == 0 ? Side::Buy : Side::Sell;
        const Price price = side == Side::Buy ? 9'990 : 10'010;

        events.clear();
        REQUIRE(exchange.submit(limit(id, account, side, 100, price), events).has_value());
        if (random() % 10 != 0) // nine in ten are cancelled at once
        {
            REQUIRE(exchange.cancel(CancelOrder{id, account, stock}, events).has_value());
        }
    }

    const Audit end = audit(exchange);
    CHECK(end.balanced());
    CHECK(end.cash == start.cash);
    CHECK(exchange.symbol(stock)->book.volume() == 0); // 9,990 never met 10,010
}
