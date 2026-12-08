// Build:  clang++ -std=c++20 21_growth.cpp -o 21_growth
#include <iostream>   // std::cout: prints text to the terminal
#include <vector>     // std::vector: a row of values that can grow

int main()
{
    std::vector<int> lapTimes {};
    for (int lap {1}; lap <= 5; ++lap)
    {
        lapTimes.push_back(84000 + lap);
        std::cout << "size " << lapTimes.size() << ", capacity " << lapTimes.capacity() << "\n";
    }

    lapTimes.reserve(50);
    std::cout << "reserve(50): size " << lapTimes.size();
    std::cout << ", capacity " << lapTimes.capacity() << "\n";

    lapTimes.resize(7);
    std::cout << "resize(7): size " << lapTimes.size() << ", last element " << lapTimes.back() << "\n";

    lapTimes.pop_back();
    lapTimes.pop_back();
    std::cout << "first " << lapTimes.front() << ", last " << lapTimes.back() << "\n";

    int* firstElement {lapTimes.data()};
    std::cout << "through a plain pointer: " << firstElement[1] << "\n";

    lapTimes.clear();
    std::cout << "clear(): size " << lapTimes.size() << ", capacity " << lapTimes.capacity() << "\n";
    std::cout << "the vector object itself is " << sizeof(lapTimes) << " bytes\n";
    return 0;
}
