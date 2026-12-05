#include "orderbook/protocol.h"

#include <algorithm>
#include <array>
#include <charconv>
#include <format>
#include <iterator>
#include <optional>
#include <system_error>
#include <variant>
#include <vector>

namespace orderbook
{

namespace
{

constexpr std::size_t max_fields = 7;
constexpr std::size_t default_depth = 10;

/// A line cut into its fields: the words between the spaces. Each word is a
/// string_view, a pointer and a length looking into the original line, so splitting
/// copies and allocates nothing.
struct Fields
{
    std::array<std::string_view, max_fields> word;
    std::size_t count = 0;
    bool too_many = false;
};

Fields split(std::string_view line)
{
    constexpr std::string_view spaces = " \t\r";
    Fields fields;

    std::size_t start = line.find_first_not_of(spaces);
    while (start != std::string_view::npos)
    {
        if (fields.count == max_fields)
        {
            fields.too_many = true;
            break;
        }
        const std::size_t end = std::min(line.find_first_of(spaces, start), line.size());
        fields.word[fields.count] = line.substr(start, end - start);
        ++fields.count;
        start = line.find_first_not_of(spaces, end);
    }
    return fields;
}

/// Reads a whole number of type T, or nothing if the text is not one. The entire
/// field must be digits, and the value must fit: "12x", "", "-5" for an unsigned
/// type, and "99999999999" for a 32-bit type are all refused.
template <typename T>
std::optional<T> parse_number(std::string_view text) noexcept
{
    T value{};
    const char* const end = text.data() + text.size();
    const std::from_chars_result result = std::from_chars(text.data(), end, value);
    if (result.ec != std::errc{} || result.ptr != end)
    {
        return std::nullopt;
    }
    return value;
}

/// Reads money written in the exchange's currency, "10.05", "10.5" or "10", as a
/// whole number of its smallest unit: 1005, 1050, 1000. No floating point is
/// involved. The part before the point and the part after it are read as two whole
/// numbers, so 10.05 cannot become 1004.9999.
std::optional<Money> parse_money(std::string_view text) noexcept
{
    const std::size_t point = text.find('.');
    const std::string_view whole_part = text.substr(0, point);
    const std::string_view fraction_part =
        point == std::string_view::npos ? std::string_view{} : text.substr(point + 1);

    // Unsigned, so "-5" is not a number here, and neither is "+5" or "".
    const auto whole = parse_number<std::uint64_t>(whole_part);
    if (!whole || *whole > static_cast<std::uint64_t>(max_supply / currency.minor_units()))
    {
        return std::nullopt;
    }
    Money amount = static_cast<Money>(*whole) * currency.minor_units();

    if (point != std::string_view::npos)
    {
        const auto fraction = parse_number<std::uint32_t>(fraction_part);
        if (!fraction || fraction_part.size() > static_cast<std::size_t>(currency.decimals))
        {
            return std::nullopt; // "10." and "10.005" are refused, not rounded
        }
        // "10.5" means fifty pence, not five: scale up for each digit left unwritten.
        Money minor = *fraction;
        for (std::size_t digits = fraction_part.size();
             digits < static_cast<std::size_t>(currency.decimals); ++digits)
        {
            minor *= 10;
        }
        amount += minor;
    }
    return amount;
}

SymbolId symbol_id(std::string_view name, const Exchange& exchange)
{
    return exchange.find_symbol(name).value_or(invalid_symbol);
}

std::expected<Command, ParseError> parse_symbol(const Fields& fields)
{
    if (fields.count != 3)
    {
        return std::unexpected(ParseError::WrongFieldCount);
    }
    const auto tick_size = parse_money(fields.word[2]);
    if (!tick_size)
    {
        return std::unexpected(ParseError::BadNumber);
    }
    return AddSymbol{std::string{fields.word[1]}, *tick_size};
}

std::expected<Command, ParseError> parse_deposit(const Fields& fields, const Exchange& exchange)
{
    if (fields.count != 4)
    {
        return std::unexpected(ParseError::WrongFieldCount);
    }
    // Cash is written as money (10000.00); shares are a plain whole number.
    const bool cash = fields.word[2] == currency.code;
    const auto account = parse_number<AccountId>(fields.word[1]);
    const auto amount = cash ? parse_money(fields.word[3]) : parse_number<Amount>(fields.word[3]);
    if (!account || !amount)
    {
        return std::unexpected(ParseError::BadNumber);
    }

    Deposit deposit{*account, std::nullopt, *amount};
    if (!cash)
    {
        deposit.symbol = symbol_id(fields.word[2], exchange);
    }
    return deposit;
}

std::expected<Command, ParseError> parse_order(const Fields& fields, Side side,
                                               const Exchange& exchange)
{
    if (fields.count != 6 && fields.count != 7)
    {
        return std::unexpected(ParseError::WrongFieldCount);
    }
    const auto id = parse_number<OrderId>(fields.word[1]);
    const auto account = parse_number<AccountId>(fields.word[2]);
    const auto quantity = parse_number<Quantity>(fields.word[4]);
    if (!id || !account || !quantity)
    {
        return std::unexpected(ParseError::BadNumber);
    }

    NewOrder order{};
    order.id = *id;
    order.account = *account;
    order.quantity = *quantity;
    order.symbol = symbol_id(fields.word[3], exchange);
    order.side = side;

    if (fields.word[5] == "MARKET")
    {
        order.type = OrderType::Market;
        order.time_in_force = TimeInForce::ImmediateOrCancel;
    }
    else
    {
        const auto price = parse_money(fields.word[5]);
        if (!price)
        {
            return std::unexpected(ParseError::BadNumber);
        }
        order.type = OrderType::Limit;
        order.time_in_force = TimeInForce::GoodTillCancel;
        order.price = *price;
    }

    if (fields.count == 7)
    {
        if (fields.word[6] != "IOC")
        {
            return std::unexpected(ParseError::BadKeyword);
        }
        order.time_in_force = TimeInForce::ImmediateOrCancel;
    }
    return order;
}

std::expected<Command, ParseError> parse_cancel(const Fields& fields, const Exchange& exchange)
{
    if (fields.count != 4)
    {
        return std::unexpected(ParseError::WrongFieldCount);
    }
    const auto id = parse_number<OrderId>(fields.word[1]);
    const auto account = parse_number<AccountId>(fields.word[2]);
    if (!id || !account)
    {
        return std::unexpected(ParseError::BadNumber);
    }
    return CancelOrder{*id, *account, symbol_id(fields.word[3], exchange)};
}

std::expected<Command, ParseError> parse_book(const Fields& fields, const Exchange& exchange)
{
    if (fields.count != 2 && fields.count != 3)
    {
        return std::unexpected(ParseError::WrongFieldCount);
    }
    std::size_t depth = default_depth;
    if (fields.count == 3)
    {
        const auto wanted = parse_number<std::size_t>(fields.word[2]);
        if (!wanted)
        {
            return std::unexpected(ParseError::BadNumber);
        }
        depth = *wanted;
    }
    return QueryBook{symbol_id(fields.word[1], exchange), depth};
}

std::expected<Command, ParseError> parse_account(const Fields& fields)
{
    if (fields.count != 2)
    {
        return std::unexpected(ParseError::WrongFieldCount);
    }
    const auto account = parse_number<AccountId>(fields.word[1]);
    if (!account)
    {
        return std::unexpected(ParseError::BadNumber);
    }
    return QueryAccount{*account};
}

std::string_view to_string(Side side) noexcept
{
    return side == Side::Buy ? "BUY" : "SELL";
}

// No `default:` in these switches, deliberately. If someone adds an enumerator and
// forgets to name it here, the compiler warns, and we build with warnings as errors.
std::string_view to_string(CancelReason reason) noexcept
{
    switch (reason)
    {
    case CancelReason::Requested: return "REQUESTED";
    case CancelReason::ImmediateOrCancel: return "IMMEDIATE_OR_CANCEL";
    case CancelReason::NoLiquidity: return "NO_LIQUIDITY";
    case CancelReason::SelfTrade: return "SELF_TRADE";
    }
    return "?";
}

std::string_view symbol_name(SymbolId id, const Exchange& exchange)
{
    const Symbol* symbol = exchange.symbol(id);
    return symbol != nullptr ? std::string_view{symbol->name} : std::string_view{"?"};
}

void format(const OrderAccepted& accepted, const Exchange& exchange, std::string& out)
{
    const NewOrder& order = accepted.order;
    std::format_to(std::back_inserter(out), "ACCEPTED {} {} {} {} {} ", order.id, order.account,
                   symbol_name(order.symbol, exchange), to_string(order.side), order.quantity);
    if (order.type == OrderType::Market)
    {
        out += "MARKET\n";
    }
    else
    {
        const bool immediate_or_cancel = order.time_in_force == TimeInForce::ImmediateOrCancel;
        std::format_to(std::back_inserter(out), "{}{}\n", format_money(order.price),
                       immediate_or_cancel ? " IOC" : "");
    }
}

void format(const Trade& trade, const Exchange& exchange, std::string& out)
{
    std::format_to(std::back_inserter(out), "TRADE {} {} {} {} {} {} {} {}\n",
                   symbol_name(trade.symbol, exchange), format_money(trade.price), trade.quantity,
                   trade.maker_order, trade.taker_order, trade.maker_account, trade.taker_account,
                   to_string(trade.taker_side));
}

void format(const OrderCancelled& cancelled, const Exchange& exchange, std::string& out)
{
    std::format_to(std::back_inserter(out), "CANCELLED {} {} {} {} {}\n", cancelled.id,
                   cancelled.account, symbol_name(cancelled.symbol, exchange), cancelled.remaining,
                   to_string(cancelled.reason));
}

/// Appends up to `depth` levels, each as " 9.90x100" (price, an x, volume), best price
/// first.
template <typename Levels>
void format_levels(const Levels& levels, std::size_t depth, std::string& out)
{
    std::size_t shown = 0;
    for (const auto& [price, level] : levels)
    {
        if (shown == depth)
        {
            break;
        }
        std::format_to(std::back_inserter(out), " {}x{}", format_money(price), level.volume());
        ++shown;
    }
}

} // namespace

std::expected<Command, ParseError> parse_command(std::string_view line, const Exchange& exchange)
{
    const Fields fields = split(line);
    if (fields.count == 0)
    {
        return std::unexpected(ParseError::Empty);
    }
    if (fields.too_many)
    {
        return std::unexpected(ParseError::WrongFieldCount);
    }

    const std::string_view verb = fields.word[0];
    if (verb == "BUY")
    {
        return parse_order(fields, Side::Buy, exchange);
    }
    if (verb == "SELL")
    {
        return parse_order(fields, Side::Sell, exchange);
    }
    if (verb == "CANCEL")
    {
        return parse_cancel(fields, exchange);
    }
    if (verb == "BOOK")
    {
        return parse_book(fields, exchange);
    }
    if (verb == "ACCOUNT")
    {
        return parse_account(fields);
    }
    if (verb == "DEPOSIT")
    {
        return parse_deposit(fields, exchange);
    }
    if (verb == "SYMBOL")
    {
        return parse_symbol(fields);
    }
    return std::unexpected(ParseError::UnknownCommand);
}

void format_event(const Event& event, const Exchange& exchange, std::string& out)
{
    // std::visit calls the lambda with whichever type the variant holds right now,
    // and overload resolution picks the matching format() above.
    std::visit([&](const auto& held) { format(held, exchange, out); }, event);
}

void format_book(const Symbol& symbol, std::size_t depth, std::string& out)
{
    const OrderBook& book = symbol.book;

    std::format_to(std::back_inserter(out), "BOOK {} LAST ", symbol.name);
    if (const auto last = book.last_price())
    {
        out += format_money(*last);
    }
    else
    {
        out += '-';
    }
    std::format_to(std::back_inserter(out), " VOLUME {} BIDS", book.volume());
    format_levels(book.bids(), depth, out);
    out += " ASKS";
    format_levels(book.asks(), depth, out);
    out += '\n';
}

void format_account(AccountId id, const Account& account, const Exchange& exchange,
                    std::string& out)
{
    std::format_to(std::back_inserter(out), "ACCOUNT {} {} {} {}", id, currency.code,
                   format_money(account.cash().available()),
                   format_money(account.cash().reserved()));

    const std::vector<Balance>& holdings = account.holdings();
    for (std::size_t i = 0; i < holdings.size(); ++i)
    {
        if (holdings[i].total() != 0)
        {
            std::format_to(std::back_inserter(out), " {} {} {}",
                           symbol_name(static_cast<SymbolId>(i), exchange), holdings[i].available(),
                           holdings[i].reserved());
        }
    }
    out += '\n';
}

std::string format_money(Money amount)
{
    if (currency.decimals == 0)
    {
        return std::to_string(amount);
    }
    // {:0{}} pads the pence with leading zeros to the currency's width: 5 becomes "05".
    return std::format("{}.{:0{}}", amount / currency.minor_units(),
                       amount % currency.minor_units(), currency.decimals);
}

std::string_view to_string(RejectReason reason) noexcept
{
    switch (reason)
    {
    case RejectReason::UnknownSymbol: return "UNKNOWN_SYMBOL";
    case RejectReason::UnknownAccount: return "UNKNOWN_ACCOUNT";
    case RejectReason::UnknownOrder: return "UNKNOWN_ORDER";
    case RejectReason::DuplicateOrderId: return "DUPLICATE_ORDER_ID";
    case RejectReason::InvalidQuantity: return "INVALID_QUANTITY";
    case RejectReason::InvalidPrice: return "INVALID_PRICE";
    case RejectReason::PriceOffTick: return "PRICE_OFF_TICK";
    case RejectReason::InsufficientFunds: return "INSUFFICIENT_FUNDS";
    case RejectReason::InsufficientShares: return "INSUFFICIENT_SHARES";
    case RejectReason::InvalidAmount: return "INVALID_AMOUNT";
    case RejectReason::DuplicateSymbol: return "DUPLICATE_SYMBOL";
    case RejectReason::TooManySymbols: return "TOO_MANY_SYMBOLS";
    }
    return "?";
}

std::string_view to_string(ParseError error) noexcept
{
    switch (error)
    {
    case ParseError::Empty: return "EMPTY_LINE";
    case ParseError::UnknownCommand: return "UNKNOWN_COMMAND";
    case ParseError::WrongFieldCount: return "WRONG_FIELD_COUNT";
    case ParseError::BadNumber: return "BAD_NUMBER";
    case ParseError::BadKeyword: return "BAD_KEYWORD";
    }
    return "?";
}

} // namespace orderbook
