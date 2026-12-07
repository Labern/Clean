// Build:  clang++ -std=c++20 deep_realcode_unpack.cpp -o deep_realcode_unpack
#include <iostream>   // std::cout: prints text to the terminal

void copyTextCompressed(char* d, const char* s)   //#compressed
{
    while ((*d++ = *s++))   //#compressed
    {
    }
}

void copyTextSpelledOut(char* destination, const char* source)   //#spelled
{
    while (true)
    {
        char character {*source};   //#read
        *destination = character;   //#write
        source = source + 1;   //#step
        destination = destination + 1;   //#step
        if (character == '\0')   //#stop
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
