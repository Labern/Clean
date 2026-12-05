#include "orderbook/exchange.h"

#include <algorithm>
#include <cstddef>
#include <utility>
#include <variant>

namespace orderbook
{

namespace
{

/// What an order holds in reserve while it rests: cash for a buy, shares for a sell.
Amount reserved_for(Side side, Price price, Quantity quantity) noexcept
{
    return side == Side::Buy ? price * Amount{quantity} : Amount{quantity};
}

} // namespace

std::expected<SymbolId, RejectReason> Exchange::add_symbol(std::string name, Price tick_size)
{
    if (name.empty() || find_symbol(name).has_value())
    {
        return std::unexpected(RejectReason::DuplicateSymbol);
    }
    if (tick_size <= 0 || tick_size > max_price)
    {
        return std::unexpected(RejectReason::InvalidPrice);
    }
    if (symbols_.size() >= invalid_symbol)
    {
        return std::unexpected(RejectReason::TooManySymbols);
    }

    const auto id = static_cast<SymbolId>(symbols_.size());
    symbols_.push_back(Symbol{std::move(name), tick_size, OrderBook{id}});
    return id;
}

std::expected<void, RejectReason> Exchange::deposit(const Deposit& deposit)
{
    if (deposit.symbol.has_value() && *deposit.symbol >= symbols_.size())
    {
        return std::unexpected(RejectReason::UnknownSymbol);
    }

    // Refuse a deposit that would take the total supply of the asset past the limit.
    // Written as a subtraction on the right, because `issued + amount` is the very
    // sum that could overflow.
    Amount& issued = deposit.symbol.has_value() ? symbols_[*deposit.symbol].issued : cash_issued_;
    if (deposit.amount <= 0 || deposit.amount > max_supply - issued)
    {
        return std::unexpected(RejectReason::InvalidAmount);
    }
    issued += deposit.amount;

    Account& account = accounts_[deposit.account]; // opens the account if it is new
    Balance& balance =
        deposit.symbol.has_value() ? account.holding(*deposit.symbol) : account.cash();
    balance.deposit(deposit.amount);
    return {};
}

std::expected<void, RejectReason> Exchange::validate(const NewOrder& order) const
{
    if (order.symbol >= symbols_.size())
    {
        return std::unexpected(RejectReason::UnknownSymbol);
    }
    if (!accounts_.contains(order.account))
    {
        return std::unexpected(RejectReason::UnknownAccount);
    }
    if (order.quantity == 0 || order.quantity > max_quantity)
    {
        return std::unexpected(RejectReason::InvalidQuantity);
    }
    if (order.type == OrderType::Limit)
    {
        if (order.price <= 0 || order.price > max_price)
        {
            return std::unexpected(RejectReason::InvalidPrice);
        }
        if (order.price % symbols_[order.symbol].tick_size != 0)
        {
            return std::unexpected(RejectReason::PriceOffTick);
        }
    }
    return {};
}

std::expected<OrderStatus, RejectReason> Exchange::submit(const NewOrder& order,
                                                          std::vector<Event>& events)
{
    // Ids must only ever go up. One comparison then guarantees an id is never seen
    // twice, without remembering every id ever used. An id is spent the moment it
    // arrives, even if the order is then rejected for another reason.
    if (order.id <= last_order_id_)
    {
        return std::unexpected(RejectReason::DuplicateOrderId);
    }
    last_order_id_ = order.id;

    if (const auto valid = validate(order); !valid)
    {
        return std::unexpected(valid.error());
    }

    OrderBook& book = symbols_[order.symbol].book;
    Account& taker = accounts_.at(order.account);
    const bool buying = order.side == Side::Buy;

    // Reserve the most this order could cost before it touches the book. A market
    // buy has no price of its own, so it reserves what the asks would charge for it
    // at this instant; nothing can change the book before it trades.
    Amount reserved = reserved_for(order.side, order.price, order.quantity);
    if (buying && order.type == OrderType::Market)
    {
        reserved = book.cost_to_buy(order.quantity);
    }

    Balance& funds = buying ? taker.cash() : taker.holding(order.symbol);
    if (!funds.reserve(reserved))
    {
        return std::unexpected(buying ? RejectReason::InsufficientFunds
                                      : RejectReason::InsufficientShares);
    }

    const std::size_t first_event = events.size();
    events.push_back(OrderAccepted{order});
    const OrderStatus status = book.submit(order, events);

    // Settle each trade the order caused, keeping count of how much of the
    // reservation is still unspent.
    for (std::size_t i = first_event + 1; i < events.size(); ++i)
    {
        if (const Trade* trade = std::get_if<Trade>(&events[i]))
        {
            reserved -= settle(*trade);
        }
    }

    // Whatever is still resting keeps its reservation. The rest goes back: price
    // improvement on a buy, or a remainder that was cancelled.
    const Order* resting = book.find(order.id);
    const Amount still_needed =
        resting != nullptr ? reserved_for(order.side, resting->price, resting->remaining) : 0;

    funds.release(reserved - still_needed);

    return status;
}

Amount Exchange::settle(const Trade& trade)
{
    const bool taker_buys = trade.taker_side == Side::Buy;
    Account& buyer = accounts_.at(taker_buys ? trade.taker_account : trade.maker_account);
    Account& seller = accounts_.at(taker_buys ? trade.maker_account : trade.taker_account);

    const Money cost = trade.price * Amount{trade.quantity};

    buyer.cash().spend(cost);
    buyer.holding(trade.symbol).deposit(trade.quantity);

    seller.holding(trade.symbol).spend(trade.quantity);
    seller.cash().deposit(cost);

    return taker_buys ? cost : Amount{trade.quantity};
}

std::expected<void, RejectReason> Exchange::cancel(const CancelOrder& cancel,
                                                   std::vector<Event>& events)
{
    if (cancel.symbol >= symbols_.size())
    {
        return std::unexpected(RejectReason::UnknownSymbol);
    }

    OrderBook& book = symbols_[cancel.symbol].book;
    const Order* order = book.find(cancel.id);

    // Someone else's order is reported exactly like an order that does not exist,
    // so that nobody can probe for other traders' orders.
    if (order == nullptr || order->account != cancel.account)
    {
        return std::unexpected(RejectReason::UnknownOrder);
    }

    // Read what we need now: the order is destroyed by book.cancel().
    const Side side = order->side;
    const Amount reserved = reserved_for(side, order->price, order->remaining);

    book.cancel(cancel.id, events);

    Account& owner = accounts_.at(cancel.account);
    Balance& funds = side == Side::Buy ? owner.cash() : owner.holding(cancel.symbol);
    funds.release(reserved);
    return {};
}

std::optional<SymbolId> Exchange::find_symbol(std::string_view name) const
{
    // A straight walk: an exchange lists a few thousand stocks at most, and this is
    // only called while reading a command, never while matching.
    const auto found = std::find_if(symbols_.begin(), symbols_.end(),
                                    [name](const Symbol& symbol) { return symbol.name == name; });
    if (found == symbols_.end())
    {
        return std::nullopt;
    }
    return static_cast<SymbolId>(found - symbols_.begin());
}

const Symbol* Exchange::symbol(SymbolId id) const
{
    return id < symbols_.size() ? &symbols_[id] : nullptr;
}

const Account* Exchange::account(AccountId id) const
{
    const auto found = accounts_.find(id);
    return found != accounts_.end() ? &found->second : nullptr;
}

} // namespace orderbook
