// Once per source file, however many headers include this one. See types.h.
#pragma once

#include "orderbook/types.h"

#include <type_traits>

namespace orderbook
{

class PriceLevel;

/// An order resting in the book.
///
/// A struct, not a class: it is plain data with no rule of its own to protect. The
/// rules (queue order, level totals) belong to PriceLevel and OrderBook, which are
/// the only code that writes to it.
///
/// The queue links live inside the order itself (an "intrusive" list). The order is
/// its own list node, so joining or leaving a queue allocates nothing, and removing
/// an order from the middle is five pointer writes: two to join its neighbours to
/// each other, three to clear its own links.
///
/// Members run from widest to narrowest. The compiler must place each member at an
/// address that is a multiple of its alignment, which for these members is their
/// size, and fills any gap with padding;
/// ordering by size leaves one gap, at the end. Written as side, id, remaining,
/// price, account and then the pointers, the same members take 64 bytes, not 56.
struct Order
{
    OrderId id;
    Price price;
    PriceLevel* level = nullptr; ///< The queue this order is waiting in.
    Order* prev = nullptr;       ///< Arrived just before this one (nearer the front).
    Order* next = nullptr;       ///< Arrived just after this one.
    Quantity remaining;          ///< Not yet traded.
    AccountId account;
    Side side;
};

static_assert(sizeof(Order) == 56, "Order has grown; check the member order");
static_assert(std::is_trivially_copyable_v<Order>);

} // namespace orderbook
