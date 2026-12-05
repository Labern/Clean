// Once per source file, however many headers include this one. See types.h.
#pragma once

#include <filesystem>
#include <fstream>
#include <string_view>

namespace orderbook
{

/// The exchange's memory: an append-only file of every command that changed its state.
///
/// A command is written here before it is applied ("write-ahead"). If the process
/// dies, starting again and feeding the journal back in rebuilds exactly the state it
/// had, because the exchange is deterministic: same commands, same order, same result.
///
/// The journal holds commands, not the trades they caused. Inputs are the smaller
/// and simpler thing to keep, and the outputs can always be recomputed from them.
///
/// No destructor, no copy or move functions written here: the std::ofstream member
/// already closes the file when the Journal is destroyed and already knows how to be
/// moved. A class that lets its members manage their own resources needs none of the
/// special functions. That is the "rule of zero".
///
/// Simplified: flush() hands the data to the operating system, which survives this
/// process crashing but not the machine losing power. A real exchange copies every
/// command to a second machine before acting on it.
class Journal
{
public:
    /// Opens the file for appending, creating it if needed.
    /// Throws std::runtime_error if it cannot be opened.
    explicit Journal(const std::filesystem::path& path);

    /// Adds one line. Throws std::runtime_error if the write fails: an exchange that
    /// cannot remember an order must not accept it.
    void append(std::string_view line);

    void flush();

private:
    std::ofstream file_;
};

} // namespace orderbook
