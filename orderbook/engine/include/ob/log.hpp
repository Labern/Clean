#pragma once

#include <string_view>

namespace ob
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
void log(LogLevel level, std::string_view message);

} // namespace ob
