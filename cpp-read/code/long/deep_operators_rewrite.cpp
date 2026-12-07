// Build:  clang++ -std=c++20 deep_operators_rewrite.cpp -o deep_operators_rewrite
#include <iostream>   // std::cout: prints text to the terminal

struct LapTime
{
    int milliseconds {0};

    LapTime
    operator+(const LapTime& other) const
    {
        return LapTime {milliseconds + other.milliseconds};
    }

    LapTime&
    operator++()
    {
        milliseconds = milliseconds + 1;
        return *this;
    }

    LapTime
    operator++(int)
    {
        LapTime before {*this};
        milliseconds = milliseconds + 1;
        return before;
    }

    int
    operator()(int laps) const
    {
        return milliseconds * laps;
    }
};

LapTime
operator*(int laps, const LapTime& lap)
{
    return LapTime {laps * lap.milliseconds};
}

int main()
{
    LapTime sectorOne {30100};
    LapTime sectorTwo {61700};

    LapTime fullLap {sectorOne + sectorTwo};
    LapTime sameLap {sectorOne.operator+(sectorTwo)};

    LapTime threeLaps {3 * fullLap};
    LapTime sameThree {operator*(3, fullLap)};

    LapTime counter {0};
    LapTime afterPrefix {++counter};
    LapTime afterPostfix {counter++};

    std::cout << fullLap.milliseconds << ' ' << sameLap.milliseconds << '\n';
    std::cout << threeLaps.milliseconds << ' ' << sameThree.milliseconds << '\n';
    std::cout << afterPrefix.milliseconds << ' ' << afterPostfix.milliseconds << ' ' << counter.milliseconds << '\n';
    std::cout << fullLap(10) << '\n';
    return 0;
}
