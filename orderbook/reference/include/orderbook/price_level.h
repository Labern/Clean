// Once per source file, however many headers include this one. See types.h.
#pragma once

#include "orderbook/order.h"
#include "orderbook/types.h"

namespace orderbook
{

/// Every order resting at one price, oldest first.
///
/// A class, because it has a rule to protect: volume() always equals the sum of
/// `remaining` over the queue, and the queue is always in arrival order. Only the
/// member functions can change either, so the rule cannot be broken from outside.
///
/// A hand-written doubly linked list, not std::list<Order>: std::list would allocate
/// a separate node for every order, and we already hold each order elsewhere (in the
/// book's hash map). Linking the orders through their own prev/next pointers gives
/// the same O(1) push and O(1) removal with no second allocation.
class PriceLevel
{
public:
    PriceLevel() = default;

    /// Orders point back at their level, so a level must never be copied or moved.
    PriceLevel(const PriceLevel&) = delete;
    PriceLevel& operator=(const PriceLevel&) = delete;

    /// Joins the back of the queue: time priority.
    void push_back(Order& order) noexcept;

    /// Unlinks an order from anywhere in the queue.
    void remove(Order& order) noexcept;

    /// Records that `quantity` of this order has traded; the order keeps its place.
    void fill(Order& order, Quantity quantity) noexcept;

    [[nodiscard]] Order* front() const noexcept { return head_; }
    [[nodiscard]] bool empty() const noexcept { return head_ == nullptr; }
    [[nodiscard]] Volume volume() const noexcept { return volume_; }

private:
    Order* head_ = nullptr; ///< Oldest order: first to trade.
    Order* tail_ = nullptr; ///< Newest order: last to trade.
    Volume volume_ = 0;
};

} // namespace orderbook
