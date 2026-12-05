#pragma once

// Small helpers that let a test say what it means in one line.

#include "orderbook/command.h"
#include "orderbook/event.h"
#include "orderbook/exchange.h"
#include "orderbook/types.h"

#include <map>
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

/// The whole exchange added up: what exists in total, and what the accounts have
/// reserved against what the books say they should have reserved.
struct Audit
{
    Amount cash = 0;                   ///< All cash in every account.
    Amount cash_reserved = 0;          ///< Cash the accounts have set aside.
    Amount cash_owed_by_bids = 0;      ///< Cash the resting bids need set aside.
    std::map<SymbolId, Amount> shares; ///< All shares of each stock.
    std::map<SymbolId, Amount> shares_reserved;
    std::map<SymbolId, Amount> shares_owed_by_asks;
    bool crossed = false; ///< True if any best bid >= best ask.

    /// The books balance if every reserved pound and share is explained by a
    /// resting order, and no book is crossed.
    [[nodiscard]] bool balanced() const
    {
        return cash_reserved == cash_owed_by_bids && shares_reserved == shares_owed_by_asks &&
               !crossed;
    }
};

inline Audit audit(const Exchange& exchange)
{
    Audit result;

    for (const auto& [id, account] : exchange.accounts())
    {
        result.cash += account.cash().total();
        result.cash_reserved += account.cash().reserved();

        const std::vector<Balance>& holdings = account.holdings();
        for (std::size_t i = 0; i < holdings.size(); ++i)
        {
            const auto symbol = static_cast<SymbolId>(i);
            result.shares[symbol] += holdings[i].total();
            result.shares_reserved[symbol] += holdings[i].reserved();
        }
    }

    for (std::size_t i = 0; i < exchange.symbols().size(); ++i)
    {
        const auto symbol = static_cast<SymbolId>(i);
        const OrderBook& book = exchange.symbols()[i].book;

        result.shares[symbol] += 0; // make sure every symbol has an entry
        result.shares_reserved[symbol] += 0;
        result.shares_owed_by_asks[symbol] += 0;

        for (const auto& [price, level] : book.bids())
        {
            result.cash_owed_by_bids += price * static_cast<Amount>(level.volume());
        }
        for (const auto& [price, level] : book.asks())
        {
            result.shares_owed_by_asks[symbol] += static_cast<Amount>(level.volume());
        }
        if (!book.bids().empty() && !book.asks().empty() &&
            book.bids().begin()->first >= book.asks().begin()->first)
        {
            result.crossed = true;
        }
    }

    return result;
}

} // namespace orderbook::test
