// Build:  clang++ -std=c++20 deep_values_edges.cpp -o deep_values_edges
#include <cstdint>    // std::int16_t, std::uint8_t, std::int64_t: whole numbers of an exact size
#include <iostream>   // std::cout: prints text to the terminal
#include <limits>     // std::numeric_limits: the smallest and largest value of a type
#include <utility>    // std::cmp_less: compares a signed and an unsigned number correctly

int main()
{
    std::cout << sizeof(char) << ' ' << sizeof(short) << ' ' << sizeof(int) << ' '
              << sizeof(long) << ' ' << sizeof(long long) << '\n';   //#sizes

    std::cout << std::numeric_limits<std::int16_t>::min() << " to "
              << std::numeric_limits<std::int16_t>::max() << '\n';   //#limits

    std::uint8_t chargePercent {250};
    chargePercent = chargePercent + 10;   //#wrap
    std::cout << static_cast<int>(chargePercent) << '\n';

    int gramsOwed {-1};
    unsigned int gramsInBowl {1};
    std::cout << (gramsOwed < gramsInBowl) << ' ' << std::cmp_less(gramsOwed, gramsInBowl) << '\n';   //#mixed

    std::uint8_t leftCells {200};
    std::uint8_t rightCells {100};
    auto allCells {leftCells + rightCells};   //#promote
    std::cout << allCells << ' ' << sizeof(allCells) << '\n';

    std::int64_t lapInMicroseconds {91'800'000};   //#digits
    std::cout << lapInMicroseconds << '\n';
    return 0;
}
