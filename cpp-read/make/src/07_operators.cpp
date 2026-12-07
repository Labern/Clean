// Build:  clang++ -std=c++20 07_operators.cpp -o 07_operators
#include <compare>    // std::strong_ordering: the type that <=> hands back
#include <iostream>   // std::cout and std::ostream: printing

struct LapTime
{
    int milliseconds {0};

    LapTime&
    operator+=(const LapTime& other)   //#pluseq
    {
        milliseconds = milliseconds + other.milliseconds;
        return *this;
    }

    auto
    operator<=>(const LapTime& other) const = default;   //#spaceship

    explicit
    operator bool() const   //#conv
    {
        return milliseconds > 0;
    }
};

LapTime
operator+(LapTime left, const LapTime& right)   //#plus
{
    left += right;
    return left;
}

std::ostream&
operator<<(std::ostream& out, const LapTime& lap)   //#stream
{
    out << lap.milliseconds / 1000 << '.' << lap.milliseconds % 1000 << "s";
    return out;
}

LapTime
operator""_ms(unsigned long long value)   //#literal
{
    return LapTime {static_cast<int>(value)};
}

class Stint
{
private:
    LapTime laps_[3];

public:
    LapTime&
    operator[](int lapNumber)   //#index
    {
        return laps_[lapNumber];
    }
};

struct SlowerThan
{
    LapTime limit;

    bool
    operator()(const LapTime& lap) const   //#call
    {
        return lap > limit;
    }
};

int main()
{
    LapTime firstLap {92450};
    LapTime secondLap {91800};

    LapTime bothLaps {firstLap + secondLap};   //#useplus
    firstLap += secondLap;   //#usepluseq
    bool secondIsFaster {secondLap < firstLap};   //#usecompare
    bool sameTime {secondLap == secondLap};   //#useequal
    std::cout << bothLaps << '\n';   //#usestream

    LapTime pitStop {24000_ms};   //#useliteral

    Stint eveningStint;
    eveningStint[0] = secondLap;   //#useindex

    SlowerThan slowerThanNinetyFive {LapTime {95000}};
    bool tooSlow {slowerThanNinetyFive(secondLap)};   //#usecall

    if (pitStop)   //#useconv
    {   //#useconv
        std::cout << "pit stop took " << pitStop << '\n';   //#useconv
    }   //#useconv

    std::cout << secondIsFaster << sameTime << tooSlow << ' ' << eveningStint[0] << '\n';
    return 0;
}
