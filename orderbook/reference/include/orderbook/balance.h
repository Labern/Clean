// Once per source file, however many headers include this one. See types.h.
#pragma once

#include "orderbook/types.h"

namespace orderbook
{

/// How much of one asset an account holds, split in two:
///
///   available  free to use for a new order
///   reserved   promised to an order that is resting in the book
///
/// An order can only rest if what it might cost has been moved to `reserved` first.
/// That is what makes it impossible to spend the same pound twice, or to sell shares
/// that are already promised to another sale.
///
/// A class, because neither part may ever go negative, and only these four
/// operations can change them.
class Balance
{
public:
    /// Adds to `available`: a deposit, or the proceeds of a trade.
    void deposit(Amount amount) noexcept;

    /// Moves `amount` from available to reserved. Changes nothing and returns false
    /// if there is not enough available.
    [[nodiscard]] bool reserve(Amount amount) noexcept;

    /// Moves `amount` back from reserved to available: a cancel, or a refund.
    void release(Amount amount) noexcept;

    /// Removes `amount` from reserved for good: it has been paid to someone else.
    void spend(Amount amount) noexcept;

    [[nodiscard]] Amount available() const noexcept { return available_; }
    [[nodiscard]] Amount reserved() const noexcept { return reserved_; }
    [[nodiscard]] Amount total() const noexcept { return available_ + reserved_; }

private:
    Amount available_ = 0;
    Amount reserved_ = 0;
};

} // namespace orderbook
