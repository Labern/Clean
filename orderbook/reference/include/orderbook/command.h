// Once per source file, however many headers include this one. See types.h.
#pragma once

#include "orderbook/types.h"

#include <cstddef>
#include <optional>
#include <string>
#include <variant>

namespace orderbook
{

/// Everything the outside world can ask of the exchange. A command is plain data: it
/// is built at the boundary, validated by the exchange, and written to the journal.

struct AddSymbol
{
    std::string name;
    Price tick_size; ///< Prices for this stock must be a whole multiple of this.
};

struct Deposit
{
    AccountId account;
    std::optional<SymbolId> symbol; ///< Empty means cash; otherwise shares of this stock.
    Amount amount;
};

struct NewOrder
{
    OrderId id;
    Price price; ///< Ignored for a market order.
    AccountId account;
    Quantity quantity;
    SymbolId symbol;
    Side side;
    OrderType type;
    TimeInForce time_in_force;
};

struct CancelOrder
{
    OrderId id;
    AccountId account;
    SymbolId symbol;
};

struct QueryBook
{
    SymbolId symbol;
    std::size_t depth; ///< How many price levels to show on each side.
};

struct QueryAccount
{
    AccountId account;
};

using Command = std::variant<AddSymbol, Deposit, NewOrder, CancelOrder, QueryBook, QueryAccount>;

} // namespace orderbook
