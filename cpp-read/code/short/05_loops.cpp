// Build:  clang++ -std=c++20 05_loops.cpp -o 05_loops
#include <cstddef>    // std::size_t: the whole-number type used for sizes and positions
#include <iostream>   // std::cout: prints text to the terminal
#include <vector>     // std::vector: a row of values that can grow

int main()
{
    std::vector<int> lapTimes {84012, 83456, 91250, 82977};

    int fastestLap {lapTimes[0]};
    for (std::size_t position {1}; position < lapTimes.size(); ++position)
    {
        if (lapTimes[position] < fastestLap)
        {
            fastestLap = lapTimes[position];
        }
    }

    int lapsUnderNinetySeconds {0};
    for (int lapTime : lapTimes)
    {
        if (lapTime >= 90000)
        {
            continue;
        }
        ++lapsUnderNinetySeconds;
    }

    for (int& lapTime : lapTimes)
    {
        if (lapTime != fastestLap && lapTime > 90000)
        {
            lapTime = 90000;
        }
    }

    int lapsToGo {3};
    while (lapsToGo > 0)
    {
        std::cout << lapsToGo << " to go\n";
        --lapsToGo;
    }

    for (const int& lapTime : lapTimes)
    {
        std::cout << lapTime << " ";
    }
    std::cout << "\nfastest " << fastestLap << ", under ninety seconds: ";
    std::cout << lapsUnderNinetySeconds << "\n";
    return 0;
}
