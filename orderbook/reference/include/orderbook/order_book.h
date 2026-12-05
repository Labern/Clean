// Once per source file, however many headers include this one. See types.h.
#pragma once

#include "orderbook/command.h"
#include "orderbook/event.h"
#include "orderbook/order.h"
#include "orderbook/price_level.h"
#include "orderbook/types.h"

#include <functional>
#include <map>
#include <optional>
#include <unordered_map>
#include <vector>

namespace orderbook
{

/// The order book for one stock: every resting order, and the rules for matching.
///
/// Three containers, each chosen for one job:
///
///   bids_, asks_  std::map, price -> PriceLevel. A map keeps its keys sorted, so the
///                 best price is always begin(), and inserting or erasing one level
///                 never moves another. That last point matters: orders hold pointers
///                 to their level.
///
///   orders_       std::unordered_map, id -> Order. Finds any resting order in
///                 constant time, which is what makes cancel constant time. It also
///                 owns the orders: an unordered_map never moves an element once it
///                 is inserted, so pointers to an Order stay valid until it is erased.
///
///   PriceLevel    the first-in, first-out queue at one price, linked through the
///                 orders themselves.
///
/// The book knows nothing about money, accounts' balances, files or sockets. It is
/// handed an order, and it appends what happened to a list of events. Given the same
/// orders in the same sequence it always produces the same events.
class OrderBook
{
public:
    /// Highest bid first: a buyer who pays more is served first.
    using Bids = std::map<Price, PriceLevel, std::greater<Price>>;
    /// Lowest ask first: a seller who asks less is served first.
    using Asks = std::map<Price, PriceLevel>;

    explicit OrderBook(SymbolId symbol);

    /// Matches the order against the other side, best price first and oldest order
    /// first at each price. What cannot trade rests in the book (a good-till-cancel
    /// limit order) or is cancelled (anything else). The order must already have
    /// been validated; the book assumes its id is unique.
    OrderStatus submit(const NewOrder& order, std::vector<Event>& events);

    /// Takes a resting order out of the book. Returns false if there is no such order.
    bool cancel(OrderId id, std::vector<Event>& events);

    /// The resting order with this id, or nullptr.
    [[nodiscard]] const Order* find(OrderId id) const;

    /// What buying `quantity` at market would cost right now, walking up the asks.
    /// If the book holds fewer shares than that, the cost of all there is.
    [[nodiscard]] Money cost_to_buy(Quantity quantity) const;

    [[nodiscard]] const Bids& bids() const noexcept { return bids_; }
    [[nodiscard]] const Asks& asks() const noexcept { return asks_; }

    /// Price of the most recent trade; empty until the first one.
    [[nodiscard]] std::optional<Price> last_price() const noexcept { return last_price_; }

    /// Shares traded since the book was created.
    [[nodiscard]] Volume volume() const noexcept { return volume_; }

private:
    /// How far matching got.
    struct MatchResult
    {
        Quantity remaining; ///< Still unfilled.
        bool self_trade;    ///< Stopped because the next maker was the taker's own order.
    };

    /// One function serves both directions: `Levels` is Asks for a buyer and Bids
    /// for a seller. Each map is sorted best-first, so the code is identical.
    template <typename Levels>
    MatchResult match(const NewOrder& taker, Levels& makers, std::vector<Event>& events);

    void rest(const NewOrder& order, Quantity remaining);
    void erase(Order& order);

    Bids bids_;
    Asks asks_;
    std::unordered_map<OrderId, Order> orders_;
    std::optional<Price> last_price_;
    Volume volume_ = 0;
    SymbolId symbol_;
};

} // namespace orderbook
