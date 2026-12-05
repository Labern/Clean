// #pragma once: however many headers include this file, a source file gets its
// contents once. Without it, a source file that reaches types.h by two routes would
// see every type here defined twice, and that is an error. The older way to say the
// same thing is an include guard, three lines wrapped around the whole file:
//
//     #ifndef ORDERBOOK_TYPES_H
//     #define ORDERBOOK_TYPES_H
//     ...
//     #endif
//
// Both are in use. #pragma once is one line and cannot be mistyped.
#pragma once

// <angle brackets> name a header that comes with the compiler or an installed
// library. "Quotes" name a header of this project, found through the -I folder
// the compiler is given.
#include <cstdint>
#include <string_view>

namespace orderbook
{

/// A price, in pence. People read and write GBP 10.05; inside it is the whole number
/// 1005. Money is never held in floating point: binary fractions cannot represent
/// 0.10 exactly, and an exchange has to add up to the penny.
/// Signed, so the difference between two prices is an ordinary subtraction.
using Price = std::int64_t;

/// An amount of money in pence: price x quantity, a cost, the proceeds of a sale.
using Money = std::int64_t;

/// Units of any asset held in a balance: pence of cash, or shares of one stock.
/// Signed, so a bookkeeping bug shows up as a negative number, not as a wrap-around
/// to eighteen quintillion.
using Amount = std::int64_t;

/// Shares in a single order. Unsigned, because a negative quantity has no meaning;
/// 32 bits, because four billion is beyond any real order and it keeps Order small.
using Quantity = std::uint32_t;

/// A running total of quantities: the depth at a price, the volume traded in a day.
/// 64 bits, so adding up many 32-bit quantities cannot overflow.
using Volume = std::uint64_t;

using OrderId = std::uint64_t;   ///< Issued once, never reused, for the life of the exchange.
using AccountId = std::uint32_t; ///< One per trader, human or bot.
using SymbolId = std::uint16_t;  ///< Index into the exchange's list of stocks.

/// Limits that keep price x quantity inside 63 bits: 10^9 x 10^9 = 10^18 < 2^63.
inline constexpr Price max_price = 1'000'000'000;
inline constexpr Quantity max_quantity = 1'000'000'000;

/// The most of any one asset that may ever be deposited, across all accounts. Trading
/// only moves an asset between accounts, so if the total fits in 63 bits then so does
/// every balance and every sum of balances, for ever.
inline constexpr Amount max_supply = 1'000'000'000'000'000'000;

/// A currency: its code as it is written on the wire, and how many digits follow the
/// decimal point. Money is always held in the currency's smallest unit, so GBP 10.05
/// is the number 1005, in pence.
struct Currency
{
    std::string_view code;
    int decimals;

    /// How many of the smallest unit make one whole: 100 pence to the pound.
    [[nodiscard]] constexpr Money minor_units() const noexcept
    {
        Money units = 1;
        for (int i = 0; i < decimals; ++i)
        {
            units *= 10;
        }
        return units;
    }
};

inline constexpr Currency pound_sterling{"GBP", 2};

/// The currency every stock on this exchange is priced in, and every account holds.
/// Simplified: one currency for the whole exchange. To trade in several, give each
/// Symbol its own Currency and each Account a cash balance per currency.
inline constexpr Currency currency = pound_sterling;

/// What a symbol name that matches no stock is turned into at the boundary.
inline constexpr SymbolId invalid_symbol = 0xFFFF;

enum class Side : std::uint8_t
{
    Buy,
    Sell,
};

enum class OrderType : std::uint8_t
{
    Limit,  ///< Trade at this price or better; the remainder may wait in the book.
    Market, ///< Trade now at whatever the book offers; never waits.
};

enum class TimeInForce : std::uint8_t
{
    GoodTillCancel,    ///< The remainder rests in the book until filled or cancelled.
    ImmediateOrCancel, ///< Trade what is possible now; cancel the remainder.
};

/// Where an order stands once the book has finished with it.
enum class OrderStatus : std::uint8_t
{
    New,             ///< Resting in the book, nothing traded yet.
    PartiallyFilled, ///< Some traded, the remainder is resting.
    Filled,          ///< Traded in full.
    Cancelled,       ///< The remainder was cancelled (some may have traded first).
};

enum class CancelReason : std::uint8_t
{
    Requested,         ///< The owner asked.
    ImmediateOrCancel, ///< The unfilled remainder of an immediate-or-cancel order.
    NoLiquidity,       ///< A market order ran out of book to trade against.
    SelfTrade,         ///< The next match would have been against the owner's own order.
};

enum class RejectReason : std::uint8_t
{
    UnknownSymbol,
    UnknownAccount,
    UnknownOrder,
    DuplicateOrderId,
    InvalidQuantity,
    InvalidPrice,
    PriceOffTick,
    InsufficientFunds,
    InsufficientShares,
    InvalidAmount,
    DuplicateSymbol,
    TooManySymbols,
};

} // namespace orderbook
