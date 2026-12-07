// Build:  clang++ -std=c++20 deep_names_lookup.cpp -o deep_names_lookup
#include <iostream>   // std::cout and std::ostream: printing

namespace paradox
{
    struct LapTime
    {
        int milliseconds;
    };

    void announce(const LapTime& lap)   //#inside
    {
        std::cout << "lap of " << lap.milliseconds << " ms\n";
    }

    std::ostream&
    operator<<(std::ostream& out, const LapTime& lap)   //#stream
    {
        out << lap.milliseconds << " ms";
        return out;
    }
}

int main()
{
    paradox::LapTime bestLap {91800};

    paradox::announce(bestLap);   //#qualified
    announce(bestLap);   //#found
    std::cout << bestLap << '\n';   //#operator
    operator<<(std::cout, bestLap);   //#byname
    std::cout << '\n';
    return 0;
}
