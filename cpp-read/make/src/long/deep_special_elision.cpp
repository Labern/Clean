// Build:  clang++ -std=c++20 deep_special_elision.cpp -o deep_special_elision
#include <iostream>   // std::cout: prints text to the terminal
#include <utility>    // std::move: marks an object as one whose insides may be taken

struct Bowl
{
    int grams {0};

    explicit Bowl(int startingGrams)
        : grams {startingGrams}
    {
        std::cout << "  constructor taking an int\n";
    }

    Bowl(const Bowl& other)
        : grams {other.grams}
    {
        std::cout << "  copy constructor\n";
    }

    Bowl(Bowl&& dying)
        : grams {dying.grams}
    {
        dying.grams = 0;
        std::cout << "  move constructor\n";
    }
};

Bowl fill(int grams)
{
    return Bowl {grams};   //#returntemp
}

Bowl fillAndCheck(int grams)
{
    Bowl freshBowl {grams};
    return freshBowl;   //#returnlocal
}

void serve(Bowl bowlToServe)   //#byvalue
{
    std::cout << "  served " << bowlToServe.grams << '\n';
}

int main()
{
    std::cout << "Bowl misatoBowl {fill(50)};\n";
    Bowl misatoBowl {fill(50)};   //#elided

    std::cout << "Bowl penPenBowl {fillAndCheck(70)};\n";
    Bowl penPenBowl {fillAndCheck(70)};   //#named

    std::cout << "serve(misatoBowl);\n";
    serve(misatoBowl);   //#copyin

    std::cout << "serve(std::move(penPenBowl));\n";
    serve(std::move(penPenBowl));   //#movein

    std::cout << "serve(fill(30));\n";
    serve(fill(30));   //#straightin
    return 0;
}
