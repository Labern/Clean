#include "lap.hpp"   // track::toMilliseconds: declared there, defined here

namespace
{
    constexpr int secondsPerMinute {60};
}

int track::toMilliseconds(int minutes, int seconds, int milliseconds)
{
    return (minutes * secondsPerMinute + seconds) * millisecondsPerSecond + milliseconds;
}
