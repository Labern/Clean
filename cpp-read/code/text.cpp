// Build:  clang++ -std=c++20 text.cpp -o text
#include <format>     // std::format: builds text from a pattern with {} holes
#include <fstream>    // std::ofstream writes a file, std::ifstream reads one
#include <iostream>   // std::cout prints, std::cin reads the keyboard
#include <sstream>    // std::istringstream: reads from a string as if it were a file
#include <string>     // std::string, std::getline, std::to_string, std::stoi

int main()
{
    std::cout << "Misato ate " << 125 << " grams\n";

    std::string report {std::format("{} ate {} grams at {:02}:00", "Pen Pen", 110, 7)};
    std::cout << report << '\n';

    std::ofstream diaryOut {"feeding_diary.txt"};
    diaryOut << "Misato 125\n";
    diaryOut << "Ranni 140\n";
    diaryOut.close();

    std::ifstream diaryIn {"feeding_diary.txt"};
    std::string line;
    while (std::getline(diaryIn, line))
    {
        std::istringstream words {line};
        std::string catName;
        int grams {0};
        words >> catName >> grams;
        std::cout << catName << " -> " << grams << '\n';
    }

    std::string asText {std::to_string(125)};
    int asNumber {std::stoi("140")};
    std::cout << asText.size() << ' ' << asNumber + 1 << '\n';

    std::cerr << "this line goes to the error stream\n";
    return 0;
}
