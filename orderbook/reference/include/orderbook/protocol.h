// Once per source file, however many headers include this one. See types.h.
#pragma once

#include "orderbook/command.h"
#include "orderbook/event.h"
#include "orderbook/exchange.h"
#include "orderbook/types.h"

#include <cstddef>
#include <expected>
#include <string>
#include <string_view>

namespace orderbook
{

/// The wire format: one command per line in, one event per line out, plain text.
///
///   SYMBOL  <name> <tick_size>
///   DEPOSIT <account> <GBP | symbol> <amount>          GBP 10000.00, or a number of shares
///   BUY     <order_id> <account> <symbol> <quantity> <price | MARKET> [IOC]
///   SELL    <order_id> <account> <symbol> <quantity> <price | MARKET> [IOC]
///   CANCEL  <order_id> <account> <symbol>
///   BOOK    <symbol> [depth]
///   ACCOUNT <account>
///
/// Prices and cash are written in pounds: 10.05, 10.5 or 10. They are turned into
/// whole pence here, at the boundary, and nothing beyond this file ever sees a decimal
/// point. Text, because a person can type it and read the journal with their own
/// eyes. Simplified: real exchanges use fixed-width binary messages, which are faster
/// to read and write but cannot be typed by hand.
///
/// This is the boundary of the system. Everything that arrives here is untrusted, so
/// this is where every field is checked for shape: the right number of fields, and
/// numbers that are numbers and fit their type. Whether an order makes business
/// sense is the exchange's job, not the parser's.

enum class ParseError
{
    Empty,
    UnknownCommand,
    WrongFieldCount,
    BadNumber,
    BadKeyword,
};

/// Turns one line of text into a command. The exchange is consulted only to turn a
/// symbol name into its id; a name it does not know becomes `invalid_symbol`, which
/// the exchange will reject with a proper reason.
[[nodiscard]] std::expected<Command, ParseError> parse_command(std::string_view line,
                                                               const Exchange& exchange);

/// Each of these appends one line, ending in a newline, to `out`.
void format_event(const Event& event, const Exchange& exchange, std::string& out);
void format_book(const Symbol& symbol, std::size_t depth, std::string& out);
void format_account(AccountId id, const Account& account, const Exchange& exchange,
                    std::string& out);

/// Whole pence as text in pounds: 1005 becomes "10.05".
[[nodiscard]] std::string format_money(Money amount);

[[nodiscard]] std::string_view to_string(RejectReason reason) noexcept;
[[nodiscard]] std::string_view to_string(ParseError error) noexcept;

} // namespace orderbook
