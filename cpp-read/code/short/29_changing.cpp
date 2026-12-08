// Build:  clang++ -std=c++20 29_changing.cpp -o 29_changing
#include <algorithm>   // std::sort, std::reverse, std::unique, std::remove_if, std::transform, std::copy, std::fill
#include <iostream>    // std::cout: prints text to the terminal
#include <iterator>    // std::back_inserter: an output position that calls push_back
#include <numeric>     // std::iota: fills a range with a rising count
#include <ranges>      // std::views::filter and std::views::transform
#include <string>      // std::string: text that looks after its own memory
#include <vector>      // std::vector: a row of values that can grow

void show(const std::string& label, const std::vector<int>& values)
{
    std::cout << label << ":";
    for (int value : values)
    {
        std::cout << " " << value;
    }
    std::cout << "\n";
}

int main()
{
    std::vector<int> lapTimes {84012, 83456, 91250, 82977, 83456};

    std::sort(lapTimes.begin(), lapTimes.end());
    show("sorted", lapTimes);

    auto slowestFirst = [](int left, int right)
    {
        return left > right;
    };
    std::sort(lapTimes.begin(), lapTimes.end(), slowestFirst);
    show("slowest first", lapTimes);

    std::reverse(lapTimes.begin(), lapTimes.end());

    auto endOfUnique {std::unique(lapTimes.begin(), lapTimes.end())};
    lapTimes.erase(endOfUnique, lapTimes.end());
    show("duplicates gone", lapTimes);

    auto isSlow = [](int lapTime)
    {
        return lapTime > 90000;
    };
    auto endOfKept {std::remove_if(lapTimes.begin(), lapTimes.end(), isSlow)};
    std::cout << "after remove_if the size is still " << lapTimes.size() << "\n";
    lapTimes.erase(endOfKept, lapTimes.end());
    show("slow laps erased", lapTimes);

    auto toWholeSeconds = [](int milliseconds)
    {
        return milliseconds / 1000;
    };
    std::vector<int> wholeSeconds {};
    std::transform(lapTimes.begin(), lapTimes.end(), std::back_inserter(wholeSeconds), toWholeSeconds);
    show("whole seconds", wholeSeconds);

    std::vector<int> lapNumbers (5);
    std::iota(lapNumbers.begin(), lapNumbers.end(), 1);
    show("lap numbers", lapNumbers);

    std::vector<int> copyOfNumbers {};
    std::copy(lapNumbers.begin(), lapNumbers.end(), std::back_inserter(copyOfNumbers));
    std::fill(lapNumbers.begin(), lapNumbers.end(), 0);
    show("filled with zero", lapNumbers);
    show("the copy", copyOfNumbers);

    std::vector<int> session {84012, 91250, 82977, 95100};
    std::ranges::sort(session);
    auto quickLapsInSeconds {session | std::views::filter([](int lapTime)
    {
        return lapTime < 90000;
    }) | std::views::transform(toWholeSeconds)};
    std::cout << "quick laps, in seconds:";
    for (int seconds : quickLapsInSeconds)
    {
        std::cout << " " << seconds;
    }
    std::cout << "\n";

    std::erase_if(session, isSlow);
    show("after erase_if", session);
    return 0;
}
