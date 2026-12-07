// Build:  clang++ -std=c++20 deep_containers_invalid.cpp -o deep_containers_invalid
#include <iostream>   // std::cout: prints text to the terminal
#include <vector>     // std::vector: a growable array, and std::erase_if: removes every element that matches

int main()
{
    std::vector<int> lapTimes {91800, 95000, 91200, 97000, 92400};

    std::vector<int>::iterator position {lapTimes.begin()};   //#iterator
    while (position != lapTimes.end())   //#loop
    {
        if (*position > 94000)
        {
            position = lapTimes.erase(position);   //#erase
        }
        else
        {
            ++position;   //#advance
        }
    }
    std::cout << lapTimes.size() << '\n';

    std::vector<int> mealGrams {40, 0, 35, 0, 50};
    std::erase_if(mealGrams, [](int grams)   //#eraseif
    {
        return grams == 0;
    });
    std::cout << mealGrams.size() << '\n';

    std::vector<int> queue {1, 2, 3};
    queue.reserve(8);   //#reserve
    int& front {queue[0]};   //#ref
    queue.push_back(4);   //#safe
    std::cout << front << ' ' << queue.capacity() << '\n';
    return 0;
}
