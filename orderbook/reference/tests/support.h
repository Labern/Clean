// Once per source file, however many headers include this one. See types.h.
#pragma once

// Small helpers that let a test say what it means in one line. They need only the
// commands and the events, so the order book's tests can use them before there is
// an exchange.

#include "orderbook/command.h"
#include "orderbook/event.h"
#include "orderbook/types.h"

#include <variant>
#include <vector>

namespace orderbook::test
{

inline NewOrder limit(OrderId id, AccountId account, Side side, Quantity quantity, Price price,
                      TimeInForce time_in_force = TimeInForce::GoodTillCancel)
{
    NewOrder order{};
    order.id = id;
    order.account = account;
    order.side = side;
    order.quantity = quantity;
    order.price = price;
    order.type = OrderType::Limit;
    order.time_in_force = time_in_force;
    return order;
}

inline NewOrder market(OrderId id, AccountId account, Side side, Quantity quantity)
{
    NewOrder order{};
    order.id = id;
    order.account = account;
    order.side = side;
    order.quantity = quantity;
    order.type = OrderType::Market;
    order.time_in_force = TimeInForce::ImmediateOrCancel;
    return order;
}

/// Every event of one type, in the order it happened.
template <typename T>
std::vector<T> only(const std::vector<Event>& events)
{
    std::vector<T> found;
    for (const Event& event : events)
    {
        if (const T* held = std::get_if<T>(&event))
        {
            found.push_back(*held);
        }
    }
    return found;
}

} // namespace orderbook::test
