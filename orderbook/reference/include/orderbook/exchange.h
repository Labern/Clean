// Once per source file, however many headers include this one. See types.h.
#pragma once

#include "orderbook/account.h"
#include "orderbook/command.h"
#include "orderbook/event.h"
#include "orderbook/order_book.h"
#include "orderbook/types.h"

#include <expected>
#include <optional>
#include <string>
#include <string_view>
#include <unordered_map>
#include <vector>

namespace orderbook
{

/// One listed stock: its name, its tick size, and its order book.
struct Symbol
{
    std::string name;
    Price tick_size;
    OrderBook book;
    Amount issued = 0; ///< Shares of this stock deposited so far, across all accounts.
};

/// The exchange: every stock's order book, every account, and the checks that stand
/// between them.
///
/// An order goes through three stages here:
///
///   1. validate  is the order well formed: a real stock, a real account, a
///                quantity and a price inside the limits and on the tick?
///   2. reserve   move the most it could cost from `available` to `reserved`;
///                an account that cannot cover it is refused here
///   3. settle    after the book has matched it, move money and shares for each
///                trade and hand back whatever was reserved but not needed
///
/// Errors are values, not exceptions. A rejected order is ordinary business, it
/// happens thousands of times a day, and the caller must deal with it: so each
/// function returns std::expected, which holds either the result or the reason for
/// refusing. The exchange never throws for a bad order.
///
/// Single-threaded on purpose. Commands are applied one at a time in the order they
/// arrive, so the same commands always produce the same events. That is what makes
/// replay possible, and what lets cost_to_buy() be exact: nothing can change the
/// book between the quote and the trade.
class Exchange
{
public:
    std::expected<SymbolId, RejectReason> add_symbol(std::string name, Price tick_size);

    /// Credits cash or shares to an account, opening the account if it is new.
    std::expected<void, RejectReason> deposit(const Deposit& deposit);

    /// Validates, reserves, matches and settles one order. On success, appends an
    /// OrderAccepted and everything that followed from it to `events`.
    std::expected<OrderStatus, RejectReason> submit(const NewOrder& order,
                                                    std::vector<Event>& events);

    /// Cancels a resting order and releases what it had reserved. Only the account
    /// that placed the order may cancel it.
    std::expected<void, RejectReason> cancel(const CancelOrder& cancel, std::vector<Event>& events);

    [[nodiscard]] std::optional<SymbolId> find_symbol(std::string_view name) const;
    [[nodiscard]] const Symbol* symbol(SymbolId id) const;
    [[nodiscard]] const Account* account(AccountId id) const;

    [[nodiscard]] const std::vector<Symbol>& symbols() const noexcept { return symbols_; }
    [[nodiscard]] const std::unordered_map<AccountId, Account>& accounts() const noexcept
    {
        return accounts_;
    }

private:
    [[nodiscard]] std::expected<void, RejectReason> validate(const NewOrder& order) const;

    /// Moves money and shares for one trade. Returns how much of the taker's
    /// reservation the trade used up.
    Amount settle(const Trade& trade);

    std::vector<Symbol> symbols_;
    std::unordered_map<AccountId, Account> accounts_;
    Amount cash_issued_ = 0; ///< Cash deposited so far, across all accounts.
    OrderId last_order_id_ = 0;
};

} // namespace orderbook
