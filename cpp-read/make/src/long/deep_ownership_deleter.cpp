// Build:  clang++ -std=c++20 deep_ownership_deleter.cpp -o deep_ownership_deleter
#include <cstdio>     // std::FILE, std::fopen, std::fputs, std::fclose: C's file functions
#include <iostream>   // std::cout: prints text to the terminal
#include <memory>     // std::unique_ptr and std::make_unique: one owner for a heap object

void closeDiary(std::FILE* file)   //#deleter
{
    std::fclose(file);
    std::cout << "  diary closed by the deleter\n";
}

int main()
{
    std::cout << "a block opens\n";
    {
        std::unique_ptr<std::FILE, void (*)(std::FILE*)> diary {std::fopen("feeding_diary.txt", "w"), closeDiary};   //#filehandle
        if (diary != nullptr)
        {
            std::fputs("Ranni 55\n", diary.get());   //#use
        }
    }   //#fileends
    std::cout << "the block closed\n";

    std::unique_ptr<int[]> mealGrams {std::make_unique<int[]>(3)};   //#array
    mealGrams[0] = 40;   //#index
    std::cout << mealGrams[0] + mealGrams[2] << '\n';

    std::cout << sizeof(std::unique_ptr<int>) << ' '
              << sizeof(std::unique_ptr<std::FILE, void (*)(std::FILE*)>) << '\n';   //#cost
    return 0;
}
