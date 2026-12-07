// Build:  clang++ -std=c++20 deep_operators_more.cpp -o deep_operators_more
#include <compare>    // std::strong_ordering: what <=> hands back
#include <cstddef>    // std::size_t: the type of sizes and counts
#include <iostream>   // std::cout and std::ostream: printing

struct LapTime
{
    int milliseconds {0};

    auto
    operator<=>(const LapTime& other) const = default;   //#spaceship
};

LapTime
operator""_ms(unsigned long long count)   //#literal
{
    return LapTime {static_cast<int>(count)};
}

std::ostream&
operator<<(std::ostream& out, const LapTime& lap)   //#stream
{
    out << lap.milliseconds << " ms";
    return out;
}

class Session
{
private:
    LapTime laps_ [3] {91'800_ms, 92'400_ms, 91'200_ms};

public:
    LapTime&
    operator[](std::size_t index)   //#index
    {
        return laps_[index];
    }

    const LapTime&
    operator[](std::size_t index) const   //#indexconst
    {
        return laps_[index];
    }
};

int main()
{
    Session practice;
    const Session& readOnly {practice};

    practice[1] = 90'900_ms;   //#write
    std::cout << readOnly[1] << '\n';   //#read

    LapTime best {91'200_ms};
    std::cout << (practice[0] > best) << (practice[2] == best) << (practice[1] <= best) << '\n';   //#compare
    std::cout << practice[0] << " then " << practice[2] << '\n';   //#chain
    return 0;
}
