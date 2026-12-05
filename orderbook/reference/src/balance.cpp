#include "orderbook/balance.h"

#include <cassert>

namespace orderbook
{

// The asserts state what must already be true when each function is called. If one
// fires, the bug is in the caller: the exchange asked for something its own
// bookkeeping says is impossible.

void Balance::deposit(Amount amount) noexcept
{
    assert(amount >= 0);
    available_ += amount;
}

bool Balance::reserve(Amount amount) noexcept
{
    assert(amount >= 0);
    if (amount > available_)
    {
        return false;
    }
    available_ -= amount;
    reserved_ += amount;
    return true;
}

void Balance::release(Amount amount) noexcept
{
    assert(amount >= 0 && amount <= reserved_);
    reserved_ -= amount;
    available_ += amount;
}

void Balance::spend(Amount amount) noexcept
{
    assert(amount >= 0 && amount <= reserved_);
    reserved_ -= amount;
}

} // namespace orderbook
