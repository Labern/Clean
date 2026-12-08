// Build:  clang++ -std=c++20 23_positions.cpp -o 23_positions
#include <iostream>   // std::cout: prints text to the terminal
#include <vector>     // std::vector: a row of values that can grow

int main()
{
    std::vector<int> lapTimes {84012, 83456, 91250, 82977};

    std::vector<int>::iterator position {lapTimes.begin()};
    std::cout << "first: " << *position << "\n";
    ++position;
    std::cout << "second: " << *position << "\n";
    *position = 83400;
    std::cout << "an iterator is " << sizeof(position) << " bytes\n";

    std::cout << "end minus begin: " << lapTimes.end() - lapTimes.begin() << "\n";
    std::cout << "third, by arithmetic: " << *(lapTimes.begin() + 2) << "\n";

    for (auto lap {lapTimes.begin()}; lap != lapTimes.end(); ++lap)
    {
        std::cout << *lap << " ";
    }
    std::cout << "\n";

    for (auto lap {lapTimes.rbegin()}; lap != lapTimes.rend(); ++lap)
    {
        std::cout << *lap << " ";
    }
    std::cout << "\n";

    for (auto lap {lapTimes.begin()}; lap != lapTimes.end(); )
    {
        if (*lap > 90000)
        {
            lap = lapTimes.erase(lap);
        }
        else
        {
            ++lap;
        }
    }
    std::cout << lapTimes.size() << " laps after erasing the slow one\n";

    std::vector<int>::const_iterator readOnly {lapTimes.cbegin()};
    std::cout << "read through a const_iterator: " << *readOnly << "\n";
    return 0;
}
