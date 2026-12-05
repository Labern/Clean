#include "ob/log.hpp"

#include <array>
#include <ctime>
#include <iostream>

namespace ob
{

namespace
{

LogLevel threshold = LogLevel::Info;

std::string_view name(LogLevel level) noexcept
{
    switch (level)
    {
    case LogLevel::Debug: return "debug";
    case LogLevel::Info: return "info";
    case LogLevel::Warning: return "warning";
    case LogLevel::Error: return "error";
    }
    return "?";
}

} // namespace

void set_log_level(LogLevel level) noexcept
{
    threshold = level;
}

void log(LogLevel level, std::string_view message)
{
    if (level < threshold)
    {
        return;
    }

    const std::time_t now = std::time(nullptr);
    std::array<char, 32> stamp{};
    std::strftime(stamp.data(), stamp.size(), "%Y-%m-%dT%H:%M:%SZ", std::gmtime(&now));

    std::cerr << stamp.data() << " [" << name(level) << "] " << message << '\n';
}

} // namespace ob
