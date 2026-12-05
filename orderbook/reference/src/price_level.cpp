// A source file includes its own header first. If the header forgot to include
// something it needs, this is where the compiler says so.
#include "orderbook/price_level.h"

#include <cassert>

namespace orderbook
{

void PriceLevel::push_back(Order& order) noexcept
{
    assert(order.level == nullptr && "order is already in a queue");

    order.level = this;
    order.prev = tail_;
    order.next = nullptr;

    if (tail_ != nullptr)
    {
        tail_->next = &order;
    }
    else
    {
        head_ = &order;
    }
    tail_ = &order;

    volume_ += order.remaining;
}

void PriceLevel::remove(Order& order) noexcept
{
    assert(order.level == this && "order is not in this queue");

    // Join the neighbours to each other. An order with no neighbour on one side was
    // the head or the tail, so that end of the queue moves instead.
    if (order.prev != nullptr)
    {
        order.prev->next = order.next;
    }
    else
    {
        head_ = order.next;
    }

    if (order.next != nullptr)
    {
        order.next->prev = order.prev;
    }
    else
    {
        tail_ = order.prev;
    }

    volume_ -= order.remaining;

    order.level = nullptr;
    order.prev = nullptr;
    order.next = nullptr;
}

void PriceLevel::fill(Order& order, Quantity quantity) noexcept
{
    assert(order.level == this && quantity <= order.remaining);

    order.remaining -= quantity;
    volume_ -= quantity;
}

} // namespace orderbook
