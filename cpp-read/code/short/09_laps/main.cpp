// Build:  clang++ -std=c++20 main.cpp lap.cpp -o laps
#include <iostream>   // std::cout: prints text to the terminal
#include "lap.hpp"    // track::toMilliseconds, track::fasterOf

int main()
{
    int firstLap {track::toMilliseconds(1, 23, 456)};
    int secondLap {track::toMilliseconds(1, 22, 980)};
    std::cout << "faster lap: " << track::fasterOf(firstLap, secondLap) << " ms\n";
    return 0;
}
