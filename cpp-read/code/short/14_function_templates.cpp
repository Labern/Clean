// Build:  clang++ -std=c++20 14_function_templates.cpp -o 14_function_templates
#include <concepts>   // std::totally_ordered: the requirement "can be compared with < and =="
#include <iostream>   // std::cout: prints text to the terminal
#include <string>     // std::string, and std::to_string: turns a number into text

template <typename T>
T smallerOf(const T& first, const T& second)
{
    if (second < first)
    {
        return second;
    }
    return first;
}

template <typename T>
    requires std::totally_ordered<T>
T largerOf(const T& first, const T& second)
{
    if (first < second)
    {
        return second;
    }
    return first;
}

template <typename T>
std::string describe(const T& value)
{
    return "a value of " + std::to_string(sizeof(value)) + " bytes";
}

template <>
std::string describe<bool>(const bool& value)
{
    if (value)
    {
        return "yes";
    }
    return "no";
}

template <typename... Numbers>
int totalOf(Numbers... numbers)
{
    return (0 + ... + numbers);
}

int main()
{
    int quickerLap {smallerOf(84012, 83456)};
    double lowerPressure {smallerOf(2.9, 2.7)};
    std::string firstByAlphabet {smallerOf(std::string {"Misato"}, std::string {"Big Man"})};
    double stated {smallerOf<double>(3, 2.5)};
    int higherBid {largerOf(15025, 14990)};

    std::cout << quickerLap << " " << lowerPressure << " " << firstByAlphabet << "\n";
    std::cout << stated << " " << higherBid << "\n";
    std::cout << describe(84012) << ", " << describe(2.9) << ", " << describe(true) << "\n";
    std::cout << totalOf(84012, 83456, 82977) << "\n";
    return 0;
}
