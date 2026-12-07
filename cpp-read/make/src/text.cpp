// Build:  clang++ -std=c++20 text.cpp -o text
#include <format>     // std::format: builds text from a pattern with {} holes
#include <fstream>    // std::ofstream writes a file, std::ifstream reads one
#include <iostream>   // std::cout prints, std::cin reads the keyboard
#include <sstream>    // std::istringstream: reads from a string as if it were a file
#include <string>     // std::string, std::getline, std::to_string, std::stoi

int main()
{
    std::cout << "Misato ate " << 125 << " grams\n";   //#cout

    std::string report {std::format("{} ate {} grams at {:02}:00", "Pen Pen", 110, 7)};   //#format
    std::cout << report << '\n';

    std::ofstream diaryOut {"feeding_diary.txt"};   //#ofstream
    diaryOut << "Misato 125\n";   //#writefile
    diaryOut << "Ranni 140\n";
    diaryOut.close();   //#close

    std::ifstream diaryIn {"feeding_diary.txt"};   //#ifstream
    std::string line;
    while (std::getline(diaryIn, line))   //#getline
    {
        std::istringstream words {line};   //#sstream
        std::string catName;
        int grams {0};
        words >> catName >> grams;   //#extract
        std::cout << catName << " -> " << grams << '\n';
    }

    std::string asText {std::to_string(125)};   //#tostring
    int asNumber {std::stoi("140")};   //#stoi
    std::cout << asText.size() << ' ' << asNumber + 1 << '\n';

    std::cerr << "this line goes to the error stream\n";   //#cerr
    return 0;
}
