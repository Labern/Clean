// Build:  clang++ -std=c++20 deep_realcode_unpack.cpp -o deep_realcode_unpack
#include <iostream>   // std::cout: prints text to the terminal

void copyTextCompressed(char* d, const char* s)
{
    while ((*d++ = *s++))
    {
    }
}

void copyTextSpelledOut(char* destination, const char* source)
{
    while (true)
    {
        char character {*source};
        *destination = character;
        source = source + 1;
        destination = destination + 1;
        if (character == '\0')
        {
            return;
        }
    }
}

int main()
{
    char first [8] {};
    char second [8] {};

    copyTextCompressed(first, "Misato");
    copyTextSpelledOut(second, "Misato");

    std::cout << first << ' ' << second << '\n';
    return 0;
}
