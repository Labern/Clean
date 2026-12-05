// Once per source file, however many headers include this one. See types.h.
#pragma once

#include "orderbook/command.h"
#include "orderbook/types.h"

#include <variant>

namespace orderbook
{

/// Everything the exchange reports back. Events are facts: once emitted they are never
/// changed, and the full state of the exchange can be rebuilt from them.

struct OrderAccepted
{
    NewOrder order;
};

/// Two orders met. The maker was resting in the book; the taker arrived and crossed it.
/// The trade always happens at the maker's price.
struct Trade
{
    OrderId maker_order;
    OrderId taker_order;
    Price price;
    AccountId maker_account;
    AccountId taker_account;
    Quantity quantity;
    SymbolId symbol;
    Side taker_side;
};

struct OrderCancelled
{
    OrderId id;
    Price price;
    AccountId account;
    Quantity remaining; ///< What was still unfilled when the order was cancelled.
    SymbolId symbol;
    Side side;
    CancelReason reason;
};

using Event = std::variant<OrderAccepted, Trade, OrderCancelled>;

} // namespace orderbook
