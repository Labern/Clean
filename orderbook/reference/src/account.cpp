#include "ob/account.hpp"

namespace ob
{

Balance& Account::holding(SymbolId symbol)
{
    if (symbol >= holdings_.size())
    {
        holdings_.resize(symbol + std::size_t{1});
    }
    return holdings_[symbol];
}

} // namespace ob
