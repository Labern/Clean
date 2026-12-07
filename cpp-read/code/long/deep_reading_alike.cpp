// Build:  clang++ -std=c++20 deep_reading_alike.cpp -o deep_reading_alike
#include <iostream>   // std::cout: prints text to the terminal

struct Bowl
{
    int grams {0};

    Bowl()
    {
        std::cout << "  default constructor\n";
    }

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

    Bowl&
    operator=(const Bowl& other)
    {
        grams = other.grams;
        std::cout << "  copy assignment, an operator function\n";
        return *this;
    }
};

int main()
{
    std::cout << "Bowl misatoBowl;\n";
    Bowl misatoBowl;

    std::cout << "Bowl penPenBowl {};\n";
    Bowl penPenBowl {};

    std::cout << "Bowl ranniBowl {50};\n";
    Bowl ranniBowl {50};

    std::cout << "Bowl bigManBowl {ranniBowl};\n";
    Bowl bigManBowl {ranniBowl};

    std::cout << "Bowl spareBowl = ranniBowl;\n";
    Bowl spareBowl = ranniBowl;

    std::cout << "spareBowl = misatoBowl;\n";
    spareBowl = misatoBowl;

    std::cout << "Bowl notABowl();\n";
    Bowl notABowl();
    std::cout << "  nothing ran: that line declared a function\n";

    std::cout << penPenBowl.grams + bigManBowl.grams + spareBowl.grams << '\n';
    return 0;
}
