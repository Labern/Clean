// Build:  clang++ -std=c++20 21_vector_of_structs.cpp -o 21_vector_of_structs
#include <iostream>    // std::cout: prints text to the terminal
#include <stdexcept>   // std::out_of_range: the exception at() throws for a bad position
#include <vector>      // std::vector: a row of values that can grow

struct Lap
{
    int number;
    int milliseconds;
};

int main()
{
    std::vector<Lap> laps {};
    laps.push_back(Lap {1, 84012});
    laps.emplace_back(2, 83456);
    laps.emplace_back(4, 82977);

    laps.insert(laps.begin() + 2, Lap {3, 91250});
    for (const Lap& lap : laps)
    {
        std::cout << "lap " << lap.number << ": " << lap.milliseconds << "\n";
    }

    laps.erase(laps.begin());
    std::cout << "after erasing the first, the row starts at lap " << laps[0].number << "\n";

    try
    {
        std::cout << laps.at(10).number << "\n";
    }
    catch (const std::out_of_range& problem)
    {
        std::cout << "at(10) refused: there are only " << laps.size() << " laps\n";
    }
    return 0;
}
