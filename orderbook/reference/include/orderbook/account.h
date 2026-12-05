// Once per source file, however many headers include this one. See types.h.
#pragma once

#include "orderbook/balance.h"
#include "orderbook/types.h"

#include <vector>

namespace orderbook
{

/// One trader's assets: a cash balance in pence and a balance of shares per stock.
///
/// Holdings are a vector indexed by SymbolId. Symbol ids are small and dense (0, 1,
/// 2, ...), so an index is a direct lookup with no hashing and no searching.
class Account
{
public:
    [[nodiscard]] Balance& cash() noexcept { return cash_; }
    [[nodiscard]] const Balance& cash() const noexcept { return cash_; }

    /// The balance of one stock, created at zero the first time it is asked for.
    /// Growing the vector can move its elements, so do not keep a reference from
    /// one call across another call for a different symbol.
    [[nodiscard]] Balance& holding(SymbolId symbol);

    /// Every holding this account has touched, indexed by SymbolId.
    [[nodiscard]] const std::vector<Balance>& holdings() const noexcept { return holdings_; }

private:
    Balance cash_;
    std::vector<Balance> holdings_;
};

} // namespace orderbook
