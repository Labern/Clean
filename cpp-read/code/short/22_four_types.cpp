// Build:  clang++ -std=c++20 22_four_types.cpp -o 22_four_types
#include <array>         // std::array: a fixed-size row whose length is part of its type
#include <cstddef>       // std::size_t: the whole-number type used for sizes and positions
#include <iostream>      // std::cout: prints text to the terminal
#include <span>          // std::span: a pointer and a length over someone else's row
#include <string>        // std::string, std::to_string, std::stoi
#include <string_view>   // std::string_view: a pointer and a length over someone else's text
#include <vector>        // std::vector: a row of values that can grow

int totalOf(std::span<const int> values)
{
    int total {0};
    for (int value : values)
    {
        total = total + value;
    }
    return total;
}

bool startsWithBig(std::string_view text)
{
    return text.substr(0, 3) == "Big";
}

int main()
{
    std::array<std::string, 4> cats {"Misato", "Pen Pen", "Ranni", "Big Man"};
    std::cout << cats.size() << " cats, the last is " << cats.back() << "\n";

    std::string greeting {"Hello, "};
    greeting += cats[2];
    std::string shout {greeting + "!"};
    std::cout << shout << " has " << shout.size() << " characters\n";

    std::size_t commaAt {shout.find(',')};
    std::cout << "comma at position " << commaAt << ", after it: ";
    std::cout << shout.substr(commaAt + 2) << "\n";
    if (shout.find("Misato") == std::string::npos)
    {
        std::cout << "Misato is not mentioned\n";
    }

    int lapNumber {std::stoi("42")};
    std::string nextLapAsText {std::to_string(lapNumber + 1)};
    std::cout << "next lap: " << nextLapAsText << "\n";

    std::cout << startsWithBig(cats[3]) << startsWithBig("Bigger") << startsWithBig(cats[0]) << "\n";

    std::vector<int> lapTimes {84012, 83456};
    std::array<int, 2> sectorTimes {28000, 27500};
    int rawTimes [3] {100, 200, 300};
    std::cout << totalOf(lapTimes) << " " << totalOf(sectorTimes) << " " << totalOf(rawTimes) << "\n";
    std::cout << sizeof(std::string_view) << " and " << sizeof(std::span<const int>) << " bytes\n";
    return 0;
}
