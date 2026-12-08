// Build:  clang++ -std=c++20 20_first_look.cpp -o 20_first_look
#include <algorithm>   // std::sort, std::find: algorithms that work between two positions
#include <iostream>    // std::cout: prints text to the terminal
#include <list>        // std::list: elements chained together, each in its own piece of memory
#include <vector>      // std::vector: a row of values that can grow

int main()
{
    std::vector<int> lapTimes {84012, 83456, 91250, 82977};
    std::sort(lapTimes.begin(), lapTimes.end());
    auto slowLap {std::find(lapTimes.begin(), lapTimes.end(), 91250)};
    std::cout << "fastest " << lapTimes.front() << ", and 91250 is at position ";
    std::cout << slowLap - lapTimes.begin() << "\n";

    std::list<int> pitStopLaps {12, 31, 47};
    auto stop {std::find(pitStopLaps.begin(), pitStopLaps.end(), 31)};
    std::cout << "found a pit stop on lap " << *stop << "\n";

    int rawTimes [3] {300, 100, 200};
    std::sort(rawTimes, rawTimes + 3);
    std::cout << rawTimes[0] << " " << rawTimes[1] << " " << rawTimes[2] << "\n";
    return 0;
}
