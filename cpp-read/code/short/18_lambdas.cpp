// Build:  clang++ -std=c++20 18_lambdas.cpp -o 18_lambdas
#include <functional>   // std::function: a box for anything callable with a given shape
#include <iostream>     // std::cout: prints text to the terminal
#include <vector>       // std::vector: a row of values that can grow

bool isUnderNinetySeconds(int lapTime)
{
    return lapTime < 90000;
}

int countLapsThat(const std::vector<int>& lapTimes, const std::function<bool(int)>& rule)
{
    int matches {0};
    for (int lapTime : lapTimes)
    {
        if (rule(lapTime))
        {
            ++matches;
        }
    }
    return matches;
}

int main()
{
    std::vector<int> lapTimes {84012, 83456, 91250, 82977};

    bool (*pointerToRule)(int) {&isUnderNinetySeconds};
    std::cout << countLapsThat(lapTimes, pointerToRule) << " under ninety seconds\n";

    int target {83500};
    auto beatsTarget = [target](int lapTime)
    {
        return lapTime < target;
    };
    std::cout << countLapsThat(lapTimes, beatsTarget) << " beat the target\n";

    int slowLapsSeen {0};
    auto notesSlowLaps = [&slowLapsSeen](int lapTime)
    {
        if (lapTime > 90000)
        {
            ++slowLapsSeen;
        }
        return lapTime > 90000;
    };
    countLapsThat(lapTimes, notesSlowLaps);
    std::cout << slowLapsSeen << " slow lap seen through the reference\n";

    target = 99999;
    std::cout << countLapsThat(lapTimes, beatsTarget) << " still beat the copied target\n";

    std::cout << "the lambda object is " << sizeof(beatsTarget) << " bytes\n";
    return 0;
}
