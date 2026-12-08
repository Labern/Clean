// Build:  clang++ -std=c++20 02_values.cpp -o 02_values
#include <cstdint>    // std::int32_t, std::uint8_t: whole numbers with an exact number of bits
#include <iostream>   // std::cout: prints text to the terminal

using Milliseconds = std::int32_t;

int main()
{
    constexpr int lapsInTheRace {5};
    const Milliseconds bestLap {83456};
    Milliseconds totalTime {bestLap * lapsInTheRace};

    int wholeSeconds {bestLap / 1000};
    int leftOver {bestLap % 1000};
    double seconds {static_cast<double>(bestLap) / 1000.0};

    std::uint8_t oneByteCounter {255};
    oneByteCounter = oneByteCounter + 1;

    auto averageLap {totalTime / lapsInTheRace};
    bool underNinetySeconds {seconds < 90.0};
    char grade {'A'};

    std::cout << wholeSeconds << " seconds and " << leftOver << " milliseconds\n";
    std::cout << seconds << " as a double\n";
    std::cout << "255 + 1 in one byte: " << static_cast<int>(oneByteCounter) << "\n";
    std::cout << "average " << averageLap << ", under ninety: " << underNinetySeconds << "\n";
    std::cout << "grade " << grade << " is stored as " << static_cast<int>(grade) << "\n";
    std::cout << "int: " << sizeof(int) << " bytes, double: " << sizeof(double) << " bytes\n";
    return 0;
}
