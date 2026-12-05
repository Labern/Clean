#include "orderbook/account.h"

#include <cstddef>

namespace orderbook
{

Balance& Account::holding(SymbolId symbol)
{
    if (symbol >= holdings_.size())
    {
        holdings_.resize(symbol + std::size_t{1});
    }
    return holdings_[symbol];
}

} // namespace orderbook
