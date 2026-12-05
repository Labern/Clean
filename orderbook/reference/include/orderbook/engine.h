// Once per source file, however many headers include this one. See types.h.
#pragma once

#include "orderbook/command.h"
#include "orderbook/event.h"
#include "orderbook/exchange.h"
#include "orderbook/journal.h"

#include <cstddef>
#include <istream>
#include <string>
#include <string_view>
#include <vector>

namespace orderbook
{

/// Text in, text out: the whole exchange behind one function.
///
/// handle() takes one line, parses it, journals it if it changes anything, applies it
/// to the exchange, and appends the resulting lines to `out`. It reads no files and
/// opens no sockets, so the same class serves the live process, replay, the tests
/// and the benchmark.
class Engine
{
public:
    void handle(std::string_view line, std::string& out);

    /// Feeds a journal back in, one line at a time, to rebuild state. Call before
    /// attach(), or every replayed line would be journalled a second time.
    /// Returns the number of lines replayed.
    std::size_t replay(std::istream& journal);

    /// From now on, write every state-changing command to this journal. The engine
    /// does not own the journal; the caller must keep it alive.
    void attach(Journal& journal) noexcept { journal_ = &journal; }

    [[nodiscard]] const Exchange& exchange() const noexcept { return exchange_; }

private:
    // One apply() per kind of command; std::visit picks the right one.
    void apply(const AddSymbol& command, std::string& out);
    void apply(const Deposit& command, std::string& out);
    void apply(const NewOrder& command, std::string& out);
    void apply(const CancelOrder& command, std::string& out);
    void apply(const QueryBook& command, std::string& out);
    void apply(const QueryAccount& command, std::string& out);

    void format_events(std::string& out);

    Exchange exchange_;
    std::vector<Event> events_;  ///< Reused for every command, so its memory is too.
    Journal* journal_ = nullptr; ///< Not owned; null while replaying or in tests.
};

} // namespace orderbook
