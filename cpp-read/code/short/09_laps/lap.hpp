#ifndef PARADOXICA_LAP_HPP
#define PARADOXICA_LAP_HPP

namespace track
{
    constexpr int millisecondsPerSecond {1000};

    int toMilliseconds(int minutes, int seconds, int milliseconds);

    inline int fasterOf(int firstLap, int secondLap)
    {
        if (firstLap < secondLap)
        {
            return firstLap;
        }
        return secondLap;
    }
}

#endif
