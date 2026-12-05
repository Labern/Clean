// OrderBook: price-time priority matching for one stock.
//
// Account 1 and account 2 are two different traders throughout. Prices are pence.

#include "orderbook/order_book.h"
#include "support.h"

#include <catch2/catch_test_macros.hpp>

#include <vector>

using namespace orderbook;
using namespace orderbook::test;

namespace
{

constexpr SymbolId stock = 0;

} // namespace

TEST_CASE("an order with nothing to trade against rests in the book")
{
    OrderBook book{stock};
    std::vector<Event> events;

    const OrderStatus status = book.submit(limit(1, 1, Side::Buy, 100, 1000), events);

    CHECK(status == OrderStatus::New);
    CHECK(events.empty());
    REQUIRE(book.find(1) != nullptr);
    CHECK(book.find(1)->remaining == 100);
    CHECK(book.bids().begin()->first == 1000);
    CHECK(book.bids().begin()->second.volume() == 100);
    CHECK(book.asks().empty());
}

TEST_CASE("bids and asks that do not cross both rest")
{
    OrderBook book{stock};
    std::vector<Event> events;

    book.submit(limit(1, 1, Side::Buy, 100, 1000), events);
    book.submit(limit(2, 2, Side::Sell, 100, 1010), events);

    CHECK(events.empty());
    CHECK(book.bids().size() == 1);
    CHECK(book.asks().size() == 1);
}

TEST_CASE("a sell at the bid price trades in full")
{
    OrderBook book{stock};
    std::vector<Event> events;
    book.submit(limit(1, 1, Side::Buy, 100, 1000), events);

    const OrderStatus status = book.submit(limit(2, 2, Side::Sell, 100, 1000), events);

    CHECK(status == OrderStatus::Filled);
    const std::vector<Trade> trades = only<Trade>(events);
    REQUIRE(trades.size() == 1);
    CHECK(trades[0].maker_order == 1);
    CHECK(trades[0].taker_order == 2);
    CHECK(trades[0].maker_account == 1);
    CHECK(trades[0].taker_account == 2);
    CHECK(trades[0].taker_side == Side::Sell);
    CHECK(trades[0].price == 1000);
    CHECK(trades[0].quantity == 100);
    CHECK(book.bids().empty());
    CHECK(book.find(1) == nullptr);
}

TEST_CASE("the trade happens at the maker's price, not the taker's")
{
    OrderBook book{stock};
    std::vector<Event> events;
    book.submit(limit(1, 1, Side::Sell, 100, 1000), events);

    // Willing to pay 1050, but the ask was resting at 1000: the buyer gets 1000.
    book.submit(limit(2, 2, Side::Buy, 100, 1050), events);

    REQUIRE(only<Trade>(events).size() == 1);
    CHECK(only<Trade>(events)[0].price == 1000);
}

TEST_CASE("price priority: the best price trades first")
{
    OrderBook book{stock};
    std::vector<Event> events;
    book.submit(limit(1, 1, Side::Sell, 100, 1020), events);
    book.submit(limit(2, 1, Side::Sell, 100, 1000), events); // cheapest, arrives second
    book.submit(limit(3, 1, Side::Sell, 100, 1010), events);

    book.submit(limit(4, 2, Side::Buy, 250, 1020), events);

    const std::vector<Trade> trades = only<Trade>(events);
    REQUIRE(trades.size() == 3);
    CHECK(trades[0].price == 1000);
    CHECK(trades[1].price == 1010);
    CHECK(trades[2].price == 1020);
    CHECK(trades[2].quantity == 50);
    CHECK(book.find(1)->remaining == 50);
}

TEST_CASE("time priority: at one price, the oldest order trades first")
{
    OrderBook book{stock};
    std::vector<Event> events;
    book.submit(limit(1, 1, Side::Buy, 100, 1000), events);
    book.submit(limit(2, 1, Side::Buy, 100, 1000), events);
    book.submit(limit(3, 1, Side::Buy, 100, 1000), events);

    book.submit(limit(4, 2, Side::Sell, 150, 1000), events);

    const std::vector<Trade> trades = only<Trade>(events);
    REQUIRE(trades.size() == 2);
    CHECK(trades[0].maker_order == 1);
    CHECK(trades[0].quantity == 100);
    CHECK(trades[1].maker_order == 2);
    CHECK(trades[1].quantity == 50);
    CHECK(book.find(2)->remaining == 50);
    CHECK(book.find(3)->remaining == 100);
}

TEST_CASE("a partly filled limit order rests the remainder at its own price")
{
    OrderBook book{stock};
    std::vector<Event> events;
    book.submit(limit(1, 1, Side::Sell, 40, 1000), events);

    const OrderStatus status = book.submit(limit(2, 2, Side::Buy, 100, 1005), events);

    CHECK(status == OrderStatus::PartiallyFilled);
    REQUIRE(book.find(2) != nullptr);
    CHECK(book.find(2)->remaining == 60);
    CHECK(book.find(2)->price == 1005);
    CHECK(book.asks().empty());
}

TEST_CASE("a limit order never trades beyond its limit")
{
    OrderBook book{stock};
    std::vector<Event> events;
    book.submit(limit(1, 1, Side::Sell, 100, 1000), events);
    book.submit(limit(2, 1, Side::Sell, 100, 1020), events);

    book.submit(limit(3, 2, Side::Buy, 200, 1010), events);

    CHECK(only<Trade>(events).size() == 1);
    CHECK(book.find(2)->remaining == 100); // 1020 was too dear
    CHECK(book.find(3)->remaining == 100); // so the buyer waits at 1010
}

TEST_CASE("a market order takes whatever price the book offers")
{
    OrderBook book{stock};
    std::vector<Event> events;
    book.submit(limit(1, 1, Side::Sell, 100, 1000), events);
    book.submit(limit(2, 1, Side::Sell, 100, 5000), events);

    const OrderStatus status = book.submit(market(3, 2, Side::Buy, 150), events);

    CHECK(status == OrderStatus::Filled);
    const std::vector<Trade> trades = only<Trade>(events);
    REQUIRE(trades.size() == 2);
    CHECK(trades[1].price == 5000);
    CHECK(trades[1].quantity == 50);
}

TEST_CASE("a market order never rests: what cannot trade is cancelled")
{
    OrderBook book{stock};
    std::vector<Event> events;
    book.submit(limit(1, 1, Side::Sell, 40, 1000), events);

    const OrderStatus status = book.submit(market(2, 2, Side::Buy, 100), events);

    CHECK(status == OrderStatus::Cancelled);
    const std::vector<OrderCancelled> cancels = only<OrderCancelled>(events);
    REQUIRE(cancels.size() == 1);
    CHECK(cancels[0].id == 2);
    CHECK(cancels[0].remaining == 60);
    CHECK(cancels[0].reason == CancelReason::NoLiquidity);
    CHECK(book.find(2) == nullptr);
    CHECK(book.bids().empty());
}

TEST_CASE("immediate-or-cancel trades what it can and cancels the remainder")
{
    OrderBook book{stock};
    std::vector<Event> events;
    book.submit(limit(1, 1, Side::Sell, 40, 1000), events);

    const OrderStatus status =
        book.submit(limit(2, 2, Side::Buy, 100, 1000, TimeInForce::ImmediateOrCancel), events);

    CHECK(status == OrderStatus::Cancelled);
    CHECK(only<Trade>(events).size() == 1);
    REQUIRE(only<OrderCancelled>(events).size() == 1);
    CHECK(only<OrderCancelled>(events)[0].remaining == 60);
    CHECK(only<OrderCancelled>(events)[0].reason == CancelReason::ImmediateOrCancel);
    CHECK(book.bids().empty());
}

TEST_CASE("cancel removes a resting order and reports what was left")
{
    OrderBook book{stock};
    std::vector<Event> events;
    book.submit(limit(1, 1, Side::Buy, 100, 1000), events);
    book.submit(limit(2, 2, Side::Sell, 30, 1000), events);
    events.clear();

    const bool cancelled = book.cancel(1, events);

    CHECK(cancelled);
    REQUIRE(only<OrderCancelled>(events).size() == 1);
    CHECK(only<OrderCancelled>(events)[0].remaining == 70);
    CHECK(only<OrderCancelled>(events)[0].reason == CancelReason::Requested);
    CHECK(book.find(1) == nullptr);
    CHECK(book.bids().empty()); // the level went with its last order
}

TEST_CASE("cancelling one order leaves the others at that price in place")
{
    OrderBook book{stock};
    std::vector<Event> events;
    book.submit(limit(1, 1, Side::Buy, 100, 1000), events);
    book.submit(limit(2, 1, Side::Buy, 100, 1000), events);
    book.submit(limit(3, 1, Side::Buy, 100, 1000), events);

    book.cancel(2, events);
    events.clear();
    book.submit(limit(4, 2, Side::Sell, 200, 1000), events);

    const std::vector<Trade> trades = only<Trade>(events);
    REQUIRE(trades.size() == 2);
    CHECK(trades[0].maker_order == 1);
    CHECK(trades[1].maker_order == 3);
}

TEST_CASE("cancelling an order that is not in the book does nothing")
{
    OrderBook book{stock};
    std::vector<Event> events;

    CHECK_FALSE(book.cancel(99, events));
    CHECK(events.empty());
}

TEST_CASE("self-trade prevention: an order never trades with its owner's other order")
{
    OrderBook book{stock};
    std::vector<Event> events;
    book.submit(limit(1, 1, Side::Sell, 100, 1000), events);

    const OrderStatus status = book.submit(limit(2, 1, Side::Buy, 100, 1000), events);

    CHECK(status == OrderStatus::Cancelled);
    CHECK(only<Trade>(events).empty());
    REQUIRE(only<OrderCancelled>(events).size() == 1);
    CHECK(only<OrderCancelled>(events)[0].reason == CancelReason::SelfTrade);
    CHECK(book.find(1)->remaining == 100); // the resting order is untouched
    CHECK(book.bids().empty());            // and the new one did not rest across it
}

TEST_CASE("self-trade prevention stops the order after it has traded with others")
{
    OrderBook book{stock};
    std::vector<Event> events;
    book.submit(limit(1, 2, Side::Sell, 50, 1000), events);
    book.submit(limit(2, 1, Side::Sell, 50, 1000), events);

    book.submit(limit(3, 1, Side::Buy, 100, 1000), events);

    REQUIRE(only<Trade>(events).size() == 1);
    CHECK(only<Trade>(events)[0].maker_account == 2);
    CHECK(only<OrderCancelled>(events)[0].remaining == 50);
}

TEST_CASE("the book keeps the last traded price and the total volume")
{
    OrderBook book{stock};
    std::vector<Event> events;
    CHECK_FALSE(book.last_price().has_value());

    book.submit(limit(1, 1, Side::Sell, 100, 1000), events);
    book.submit(limit(2, 1, Side::Sell, 100, 1010), events);
    book.submit(limit(3, 2, Side::Buy, 150, 1010), events);

    CHECK(book.last_price() == 1010);
    CHECK(book.volume() == 150);
}

TEST_CASE("cost_to_buy walks up the asks without changing them")
{
    OrderBook book{stock};
    std::vector<Event> events;
    book.submit(limit(1, 1, Side::Sell, 100, 1000), events);
    book.submit(limit(2, 1, Side::Sell, 100, 1010), events);

    CHECK(book.cost_to_buy(50) == 50 * 1000);
    CHECK(book.cost_to_buy(150) == 100 * 1000 + 50 * 1010);
    CHECK(book.cost_to_buy(1000) == 100 * 1000 + 100 * 1010); // all there is
    CHECK(book.asks().size() == 2);
}

TEST_CASE("a crash: one market sell sweeps every bid and the book survives")
{
    OrderBook book{stock};
    std::vector<Event> events;
    OrderId id = 0;
    for (Price price = 1000; price > 900; --price)
    {
        book.submit(limit(++id, 1, Side::Buy, 10, price), events);
    }
    REQUIRE(book.bids().size() == 100);
    events.clear();

    const OrderStatus status = book.submit(market(++id, 2, Side::Sell, 5000), events);

    CHECK(status == OrderStatus::Cancelled); // 1000 shares of bids, 5000 for sale
    CHECK(only<Trade>(events).size() == 100);
    CHECK(only<Trade>(events).front().price == 1000);
    CHECK(only<Trade>(events).back().price == 901);
    CHECK(only<OrderCancelled>(events)[0].remaining == 4000);
    CHECK(book.bids().empty());
    CHECK(book.volume() == 1000);

    // The book still works afterwards.
    CHECK(book.submit(limit(++id, 1, Side::Buy, 10, 500), events) == OrderStatus::New);
}
