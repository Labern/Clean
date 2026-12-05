// Once per source file, however many headers include this one. See types.h.
#pragma once

#include <string_view>

namespace orderbook
{

enum class LogLevel
{
    Debug,
    Info,
    Warning,
    Error,
};

/// Messages below this level are dropped. The default is Info.
void set_log_level(LogLevel level) noexcept;

/// Writes one timestamped line to standard error. Standard output carries the
/// exchange's events and nothing else, so logging can never corrupt the event stream.
void write_log(LogLevel level, std::string_view message);

} // namespace orderbook
