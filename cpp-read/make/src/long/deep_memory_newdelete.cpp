// Build:  clang++ -std=c++20 deep_memory_newdelete.cpp -o deep_memory_newdelete
#include <cstdio>     // std::printf: prints without asking the heap for anything
#include <cstdlib>    // std::malloc and std::free: the C heap functions
#include <new>        // std::bad_alloc: what operator new throws when no memory is left
#include <vector>     // std::vector: a growable array

void* operator new(std::size_t byteCount)   //#opnew
{
    void* memory {std::malloc(byteCount)};
    if (memory == nullptr)
    {
        throw std::bad_alloc {};
    }
    std::printf("    heap: %zu bytes handed out\n", byteCount);
    return memory;
}

void operator delete(void* memory) noexcept   //#opdelete
{
    std::printf("    heap: memory handed back\n");
    std::free(memory);
}

void operator delete(void* memory, std::size_t) noexcept   //#opdelete
{
    std::printf("    heap: memory handed back\n");
    std::free(memory);
}

struct Cat
{
    int gramsEaten;

    explicit Cat(int startingGrams)
        : gramsEaten {startingGrams}
    {
        std::printf("    Cat constructor runs\n");
    }

    ~Cat()
    {
        std::printf("    Cat destructor runs\n");
    }
};

int main()
{
    std::printf("Cat* misato {new Cat {40}};\n");
    Cat* misato {new Cat {40}};   //#new

    std::printf("delete misato;\n");
    delete misato;   //#delete

    std::printf("std::vector<int> mealGrams;\n");
    std::vector<int> mealGrams;   //#emptyvector

    std::printf("five push_back calls\n");
    for (int grams {40}; grams < 45; ++grams)
    {
        mealGrams.push_back(grams);   //#push
    }

    std::printf("the closing brace of main\n");
    return 0;
}   //#end
