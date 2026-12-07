// Build:  clang++ -std=c++20 deep_operators_rewrite.cpp -o deep_operators_rewrite
#include <iostream>   // std::cout: prints text to the terminal

struct LapTime
{
    int milliseconds {0};

    LapTime
    operator+(const LapTime& other) const   //#member
    {
        return LapTime {milliseconds + other.milliseconds};
    }

    LapTime&
    operator++()   //#prefix
    {
        milliseconds = milliseconds + 1;
        return *this;
    }

    LapTime
    operator++(int)   //#postfix
    {
        LapTime before {*this};
        milliseconds = milliseconds + 1;
        return before;
    }

    int
    operator()(int laps) const   //#call
    {
        return milliseconds * laps;
    }
};

LapTime
operator*(int laps, const LapTime& lap)   //#free
{
    return LapTime {laps * lap.milliseconds};
}

int main()
{
    LapTime sectorOne {30100};
    LapTime sectorTwo {61700};

    LapTime fullLap {sectorOne + sectorTwo};   //#useplus
    LapTime sameLap {sectorOne.operator+(sectorTwo)};   //#byname

    LapTime threeLaps {3 * fullLap};   //#usefree
    LapTime sameThree {operator*(3, fullLap)};   //#freebyname

    LapTime counter {0};
    LapTime afterPrefix {++counter};   //#useprefix
    LapTime afterPostfix {counter++};   //#usepostfix

    std::cout << fullLap.milliseconds << ' ' << sameLap.milliseconds << '\n';
    std::cout << threeLaps.milliseconds << ' ' << sameThree.milliseconds << '\n';
    std::cout << afterPrefix.milliseconds << ' ' << afterPostfix.milliseconds << ' ' << counter.milliseconds << '\n';
    std::cout << fullLap(10) << '\n';   //#usecall
    return 0;
}
