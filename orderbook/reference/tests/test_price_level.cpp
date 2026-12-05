// PriceLevel: the first-in, first-out queue of orders at one price.

#include "orderbook/order.h"
#include "orderbook/price_level.h"

#include <catch2/catch_test_macros.hpp>

#include <vector>

using namespace orderbook;

namespace
{

Order order_of(OrderId id, Quantity quantity)
{
    Order order{};
    order.id = id;
    order.remaining = quantity;
    return order;
}

/// The ids in the queue, front to back, read by following the `next` pointers.
std::vector<OrderId> queue_of(const PriceLevel& level)
{
    std::vector<OrderId> ids;
    for (const Order* order = level.front(); order != nullptr; order = order->next)
    {
        ids.push_back(order->id);
    }
    return ids;
}

} // namespace

TEST_CASE("Order is 56 bytes: members ordered widest first leave one gap, at the end")
{
    // The same members in a careless order. The compiler has to pad after `side`,
    // after `remaining` and after `account` to keep each wider member aligned.
    struct Careless
    {
        Side side;
        OrderId id;
        Quantity remaining;
        Price price;
        AccountId account;
        PriceLevel* level;
        Order* prev;
        Order* next;
    };

    CHECK(sizeof(Order) == 56);
    CHECK(sizeof(Careless) == 64);
    CHECK(alignof(Order) == 8);
}

TEST_CASE("a new level is empty")
{
    PriceLevel level;

    CHECK(level.empty());
    CHECK(level.front() == nullptr);
    CHECK(level.volume() == 0);
}

TEST_CASE("orders queue in the order they arrive")
{
    PriceLevel level;
    Order first = order_of(1, 100);
    Order second = order_of(2, 50);
    Order third = order_of(3, 25);

    level.push_back(first);
    level.push_back(second);
    level.push_back(third);

    CHECK(queue_of(level) == std::vector<OrderId>{1, 2, 3});
    CHECK(level.volume() == 175);
    CHECK(first.level == &level);
}

TEST_CASE("an order can leave from the front, the middle or the back")
{
    PriceLevel level;
    Order a = order_of(1, 10);
    Order b = order_of(2, 20);
    Order c = order_of(3, 30);
    Order d = order_of(4, 40);
    level.push_back(a);
    level.push_back(b);
    level.push_back(c);
    level.push_back(d);

    SECTION("from the middle: its neighbours join up")
    {
        level.remove(b);
        CHECK(queue_of(level) == std::vector<OrderId>{1, 3, 4});
        CHECK(level.volume() == 80);
        CHECK(a.next == &c);
        CHECK(c.prev == &a);
    }

    SECTION("from the front: the next order becomes the front")
    {
        level.remove(a);
        CHECK(queue_of(level) == std::vector<OrderId>{2, 3, 4});
        CHECK(level.front() == &b);
        CHECK(b.prev == nullptr);
    }

    SECTION("from the back: a later arrival still joins behind what is left")
    {
        level.remove(d);
        Order e = order_of(5, 50);
        level.push_back(e);
        CHECK(queue_of(level) == std::vector<OrderId>{1, 2, 3, 5});
        level.remove(e);
    }

    SECTION("a removed order is fully detached")
    {
        level.remove(c);
        CHECK(c.level == nullptr);
        CHECK(c.prev == nullptr);
        CHECK(c.next == nullptr);
    }
}

TEST_CASE("removing the only order leaves the level empty")
{
    PriceLevel level;
    Order only = order_of(1, 100);
    level.push_back(only);

    level.remove(only);

    CHECK(level.empty());
    CHECK(level.volume() == 0);
}

TEST_CASE("a partial fill shrinks the order and the level, and keeps its place")
{
    PriceLevel level;
    Order first = order_of(1, 100);
    Order second = order_of(2, 100);
    level.push_back(first);
    level.push_back(second);

    level.fill(first, 30);

    CHECK(first.remaining == 70);
    CHECK(level.volume() == 170);
    CHECK(level.front() == &first);
}
