// Build:  clang++ -std=c++20 deep_values_fractions.cpp -o deep_values_fractions
#include <cmath>      // std::abs: the distance of a number from zero
#include <cstdint>    // std::int64_t: a whole number of exactly 64 bits
#include <iomanip>    // std::setprecision: how many digits a stream prints
#include <iostream>   // std::cout: prints text to the terminal

int main()
{
    double tenPence {0.1};
    double twentyPence {0.2};
    double thirtyPence {0.3};

    std::cout << (tenPence + twentyPence == thirtyPence) << '\n';   //#notequal
    std::cout << std::setprecision(17) << tenPence + twentyPence << '\n';   //#digits

    double difference {std::abs((tenPence + twentyPence) - thirtyPence)};
    std::cout << (difference < 0.000001) << '\n';   //#tolerance

    std::int64_t tenPenceExact {10};
    std::int64_t twentyPenceExact {20};
    std::int64_t thirtyPenceExact {30};
    std::cout << (tenPenceExact + twentyPenceExact == thirtyPenceExact) << '\n';   //#pence

    float coarseLap {91.8f};
    double fineLap {91.8};
    std::cout << coarseLap << ' ' << fineLap << '\n';   //#float

    int wholeSeconds {static_cast<int>(fineLap)};   //#truncate
    std::cout << wholeSeconds << ' ' << 7 / 2 << ' ' << 7 / 2.0 << '\n';   //#intdiv
    return 0;
}
