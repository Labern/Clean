// Once per source file, however many headers include this one. See types.h.
#pragma once

// The audit: the whole exchange added up, to check that nothing was created,
// destroyed or left reserved without a reason.

#include "orderbook/balance.h"
#include "orderbook/exchange.h"
#include "orderbook/order_book.h"
#include "orderbook/types.h"

#include <cstddef>
#include <map>
#include <vector>

namespace orderbook::test
{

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
