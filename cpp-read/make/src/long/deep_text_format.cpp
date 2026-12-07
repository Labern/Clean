// Build:  clang++ -std=c++20 deep_text_format.cpp -o deep_text_format
#include <format>     // std::format: builds text from a pattern
#include <iostream>   // std::cout: prints text to the terminal
#include <string>     // std::string: text that owns its own memory

int main()
{
    std::string car {"Model S"};
    int lapNumber {7};
    double seconds {91.8};
    int priceInPence {1005};

    std::cout << std::format("{} lap {} took {} s\n", car, lapNumber, seconds);   //#plain
    std::cout << std::format("[{:>10}] [{:<10}] [{:^10}]\n", car, car, car);   //#align
    std::cout << std::format("[{:03}] [{:5}] [{:<5}]\n", lapNumber, lapNumber, lapNumber);   //#numbers
    std::cout << std::format("[{:.1f}] [{:8.3f}] [{:e}]\n", seconds, seconds, seconds);   //#precision
    std::cout << std::format("[{:x}] [{:#x}] [{:b}] [{:#010b}]\n", 202, 202, 202, 202);   //#bases
    std::cout << std::format("GBP {}.{:02}\n", priceInPence / 100, priceInPence % 100);   //#pence
    std::cout << std::format("{1} then {0} then {1}\n", "first", "second");   //#positions
    std::cout << std::format("{{braces}} are doubled\n");   //#escape
    return 0;
}
