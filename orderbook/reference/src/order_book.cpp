#include "orderbook/order_book.h"

#include <algorithm>
#include <cassert>

namespace orderbook
{

namespace
{

/// Would the taker accept a trade at the maker's price?
bool crosses(const NewOrder& taker, Price maker_price) noexcept
{
    if (taker.type == OrderType::Market)
    {
        return true;
    }
    return taker.side == Side::Buy ? maker_price <= taker.price : maker_price >= taker.price;
}

} // namespace

OrderBook::OrderBook(SymbolId symbol)
    : symbol_(symbol)
{
}

OrderStatus OrderBook::submit(const NewOrder& order, std::vector<Event>& events)
{
    assert(order.quantity > 0 && !orders_.contains(order.id));

    const MatchResult matched =
        order.side == Side::Buy ? match(order, asks_, events) : match(order, bids_, events);
    if (matched.remaining == 0)
    {
        return OrderStatus::Filled;
    }

    // An order stopped by self-trade prevention must not rest: it would sit in the
    // book at a price that crosses the owner's other order, and a crossed book is
    // a broken book.
    const bool may_rest = order.type == OrderType::Limit &&
                          order.time_in_force == TimeInForce::GoodTillCancel && !matched.self_trade;
    if (may_rest)
    {
        rest(order, matched.remaining);
        return matched.remaining == order.quantity ? OrderStatus::New
                                                   : OrderStatus::PartiallyFilled;
    }

    CancelReason reason = CancelReason::ImmediateOrCancel;
    if (matched.self_trade)
    {
        reason = CancelReason::SelfTrade;
    }
    else if (order.type == OrderType::Market)
    {
        reason = CancelReason::NoLiquidity;
    }
    events.push_back(OrderCancelled{order.id, order.price, order.account, matched.remaining,
                                    symbol_, order.side, reason});
    return OrderStatus::Cancelled;
}

template <typename Levels>
OrderBook::MatchResult OrderBook::match(const NewOrder& taker, Levels& makers,
                                        std::vector<Event>& events)
{
    Quantity remaining = taker.quantity;

    while (remaining > 0 && !makers.empty())
    {
        const auto best = makers.begin();
        const Price price = best->first;
        PriceLevel& level = best->second;

        if (!crosses(taker, price))
        {
            break;
        }

        Order& maker = *level.front();
        if (maker.account == taker.account)
        {
            return {remaining, true};
        }

        const Quantity traded = std::min(remaining, maker.remaining);
        events.push_back(Trade{maker.id, taker.id, price, maker.account, taker.account, traded,
                               symbol_, taker.side});
        remaining -= traded;
        volume_ += traded;
        last_price_ = price;

        if (traded == maker.remaining)
        {
            erase(maker); // also erases the level if this was its last order
        }
        else
        {
            level.fill(maker, traded);
        }
    }

    return {remaining, false};
}

void OrderBook::rest(const NewOrder& order, Quantity remaining)
{
    Order& resting = orders_[order.id];
    resting.id = order.id;
    resting.price = order.price;
    resting.remaining = remaining;
    resting.account = order.account;
    resting.side = order.side;

    // operator[] creates the level if this is the first order at that price.
    if (order.side == Side::Buy)
    {
        bids_[order.price].push_back(resting);
    }
    else
    {
        asks_[order.price].push_back(resting);
    }
}

bool OrderBook::cancel(OrderId id, std::vector<Event>& events)
{
    const auto found = orders_.find(id);
    if (found == orders_.end())
    {
        return false;
    }

    Order& order = found->second;
    events.push_back(OrderCancelled{order.id, order.price, order.account, order.remaining, symbol_,
                                    order.side, CancelReason::Requested});
    erase(order);
    return true;
}

/// Unlinks the order from its queue and destroys it. Finding and unlinking are
/// constant time. If the order was the last at its price the level goes too, and
/// erasing a key from a map costs O(log levels).
void OrderBook::erase(Order& order)
{
    PriceLevel& level = *order.level;
    level.remove(order);

    if (level.empty())
    {
        if (order.side == Side::Buy)
        {
            bids_.erase(order.price);
        }
        else
        {
            asks_.erase(order.price);
        }
    }

    // Copy the id first: erasing destroys the order, and the id with it.
    const OrderId id = order.id;
    orders_.erase(id);
}

const Order* OrderBook::find(OrderId id) const
{
    const auto found = orders_.find(id);
    return found != orders_.end() ? &found->second : nullptr;
}

Money OrderBook::cost_to_buy(Quantity quantity) const
{
    Money cost = 0;
    Volume wanted = quantity;

    for (const auto& [price, level] : asks_)
    {
        if (wanted == 0)
        {
            break;
        }
        const Volume taken = std::min(wanted, level.volume());
        cost += price * static_cast<Money>(taken);
        wanted -= taken;
    }

    return cost;
}

} // namespace orderbook
