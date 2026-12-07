// Build:  clang++ -std=c++20 07_operators.cpp -o 07_operators
#include <compare>    // std::strong_ordering: the type that <=> hands back
#include <iostream>   // std::cout and std::ostream: printing

struct LapTime
{
    int milliseconds {0};

    LapTime&
    operator+=(const LapTime& other)
    {
        milliseconds = milliseconds + other.milliseconds;
        return *this;
    }

    auto
    operator<=>(const LapTime& other) const = default;

    explicit
    operator bool() const
    {
        return milliseconds > 0;
    }
};

LapTime
operator+(LapTime left, const LapTime& right)
{
    left += right;
    return left;
}

std::ostream&
operator<<(std::ostream& out, const LapTime& lap)
{
    out << lap.milliseconds / 1000 << '.' << lap.milliseconds % 1000 << "s";
    return out;
}

LapTime
operator""_ms(unsigned long long value)
{
    return LapTime {static_cast<int>(value)};
}

class Stint
{
private:
    LapTime laps_[3];

public:
    LapTime&
    operator[](int lapNumber)
    {
        return laps_[lapNumber];
    }
};

struct SlowerThan
{
    LapTime limit;

    bool
    operator()(const LapTime& lap) const
    {
        return lap > limit;
    }
};

int main()
{
    LapTime firstLap {92450};
    LapTime secondLap {91800};

    LapTime bothLaps {firstLap + secondLap};
    firstLap += secondLap;
    bool secondIsFaster {secondLap < firstLap};
    bool sameTime {secondLap == secondLap};
    std::cout << bothLaps << '\n';

    LapTime pitStop {24000_ms};

    Stint eveningStint;
    eveningStint[0] = secondLap;

    SlowerThan slowerThanNinetyFive {LapTime {95000}};
    bool tooSlow {slowerThanNinetyFive(secondLap)};

    if (pitStop)
    {
        std::cout << "pit stop took " << pitStop << '\n';
    }

    std::cout << secondIsFaster << sameTime << tooSlow << ' ' << eveningStint[0] << '\n';
    return 0;
}
