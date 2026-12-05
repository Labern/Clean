#include "orderbook/engine.h"

#include "orderbook/protocol.h"

#include <cassert>
#include <format>
#include <iterator>
#include <variant>

namespace orderbook
{

namespace
{

/// Queries only read, so they are not journalled; everything else is.
bool changes_state(const Command& command) noexcept
{
    return !std::holds_alternative<QueryBook>(command) &&
           !std::holds_alternative<QueryAccount>(command);
}

void format_error(std::string_view reason, std::string_view detail, std::string& out)
{
    std::format_to(std::back_inserter(out), "ERROR {} {}\n", reason, detail);
}

} // namespace

void Engine::handle(std::string_view line, std::string& out)
{
    const auto command = parse_command(line, exchange_);
    if (!command)
    {
        format_error(to_string(command.error()), line, out);
        return;
    }

    // Write-ahead: remember the command before acting on it. Rejected orders are
    // journalled too, because a rejected order still uses up its id.
    if (journal_ != nullptr && changes_state(*command))
    {
        journal_->append(line);
    }

    std::visit([&](const auto& held) { apply(held, out); }, *command);
}

std::size_t Engine::replay(std::istream& journal)
{
    assert(journal_ == nullptr && "replay before attaching the journal");

    std::string line;
    std::string discarded;
    std::size_t count = 0;
    while (std::getline(journal, line))
    {
        discarded.clear();
        handle(line, discarded);
        ++count;
    }
    return count;
}

void Engine::apply(const AddSymbol& command, std::string& out)
{
    const auto id = exchange_.add_symbol(command.name, command.tick_size);
    if (!id)
    {
        format_error(to_string(id.error()), command.name, out);
        return;
    }
    std::format_to(std::back_inserter(out), "SYMBOL {} {}\n", command.name,
                   format_money(command.tick_size));
}

void Engine::apply(const Deposit& command, std::string& out)
{
    const auto deposited = exchange_.deposit(command);
    if (!deposited)
    {
        format_error(to_string(deposited.error()), "DEPOSIT", out);
        return;
    }

    // Cash is echoed as money; shares as a plain count.
    if (command.symbol.has_value())
    {
        std::format_to(std::back_inserter(out), "DEPOSITED {} {} {}\n", command.account,
                       exchange_.symbol(*command.symbol)->name, command.amount);
    }
    else
    {
        std::format_to(std::back_inserter(out), "DEPOSITED {} {} {}\n", command.account,
                       currency.code, format_money(command.amount));
    }
}

void Engine::apply(const NewOrder& command, std::string& out)
{
    events_.clear();
    const auto status = exchange_.submit(command, events_);
    if (!status)
    {
        std::format_to(std::back_inserter(out), "REJECTED {} {} {}\n", command.id, command.account,
                       to_string(status.error()));
        return;
    }
    format_events(out);
}

void Engine::apply(const CancelOrder& command, std::string& out)
{
    events_.clear();
    const auto cancelled = exchange_.cancel(command, events_);
    if (!cancelled)
    {
        std::format_to(std::back_inserter(out), "CANCEL_REJECTED {} {} {}\n", command.id,
                       command.account, to_string(cancelled.error()));
        return;
    }
    format_events(out);
}

void Engine::apply(const QueryBook& command, std::string& out)
{
    const Symbol* symbol = exchange_.symbol(command.symbol);
    if (symbol == nullptr)
    {
        format_error(to_string(RejectReason::UnknownSymbol), "BOOK", out);
        return;
    }
    format_book(*symbol, command.depth, out);
}

void Engine::apply(const QueryAccount& command, std::string& out)
{
    const Account* account = exchange_.account(command.account);
    if (account == nullptr)
    {
        format_error(to_string(RejectReason::UnknownAccount), "ACCOUNT", out);
        return;
    }
    format_account(command.account, *account, exchange_, out);
}

void Engine::format_events(std::string& out)
{
    for (const Event& event : events_)
    {
        format_event(event, exchange_, out);
    }
}

} // namespace orderbook
