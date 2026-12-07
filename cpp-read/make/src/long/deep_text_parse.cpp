// Build:  clang++ -std=c++20 deep_text_parse.cpp -o deep_text_parse
#include <charconv>       // std::from_chars: turns text into a number and reports failure without throwing
#include <iostream>       // std::cout: prints text to the terminal
#include <string>         // std::string: text that owns its own memory
#include <string_view>    // std::string_view: a view of text owned by something else
#include <system_error>   // std::errc: the error codes std::from_chars reports
#include <vector>         // std::vector: a growable array

std::vector<std::string_view> splitOnSpaces(std::string_view line)   //#split
{
    std::vector<std::string_view> words;
    std::size_t start {0};
    while (start < line.size())
    {
        std::size_t end {line.find(' ', start)};   //#find
        if (end == std::string_view::npos)
        {
            end = line.size();
        }
        if (end > start)
        {
            words.push_back(line.substr(start, end - start));   //#substr
        }
        start = end + 1;
    }
    return words;
}

bool toInt(std::string_view text, int& result)   //#toint
{
    const char* first {text.data()};
    const char* last {text.data() + text.size()};
    std::from_chars_result outcome {std::from_chars(first, last, result)};   //#fromchars
    return outcome.ec == std::errc {} && outcome.ptr == last;   //#check
}

int main()
{
    std::string command {"BUY PEN 10 1005"};
    std::vector<std::string_view> words {splitOnSpaces(command)};

    int quantity {0};
    int price {0};
    if (words.size() == 4 && toInt(words[2], quantity) && toInt(words[3], price))   //#use
    {
        std::cout << words[0] << ' ' << words[1] << ' ' << quantity * price << '\n';
    }

    int unused {0};
    std::cout << toInt("12abc", unused) << toInt("", unused) << toInt("99999999999", unused) << '\n';   //#refuse
    return 0;
}
