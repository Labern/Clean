// Build:  clang++ -std=c++20 deep_machine_undefined.cpp -o deep_machine_undefined
#include <array>      // std::array: a fixed-size array that knows its length
#include <iostream>   // std::cout: prints text to the terminal
#include <limits>     // std::numeric_limits: the smallest and largest value of a type

bool addWouldOverflow(int left, int right)   //#check
{
    if (right > 0)
    {
        return left > std::numeric_limits<int>::max() - right;
    }
    return left < std::numeric_limits<int>::min() - right;
}

int main()
{
    int odometerMetres {std::numeric_limits<int>::max()};

    if (addWouldOverflow(odometerMetres, 1))   //#guard
    {
        std::cout << "adding one more metre would overflow\n";
    }

    std::array<int, 3> cellTemperatures {21, 22, 23};
    std::size_t wantedCell {3};
    if (wantedCell < cellTemperatures.size())   //#bounds
    {
        std::cout << cellTemperatures[wantedCell] << '\n';
    }
    else
    {
        std::cout << "there is no cell " << wantedCell << '\n';
    }

    const int* maybeNothing {nullptr};
    if (maybeNothing != nullptr)   //#null
    {
        std::cout << *maybeNothing << '\n';
    }

    int shiftAmount {40};
    if (shiftAmount < 32)   //#shift
    {
        std::cout << (1 << shiftAmount) << '\n';
    }
    std::cout << "every check passed without touching undefined behaviour\n";
    return 0;
}
