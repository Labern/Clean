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
    Bowl misatoBowl;   //#a

    std::cout << "Bowl penPenBowl {};\n";
    Bowl penPenBowl {};   //#b

    std::cout << "Bowl ranniBowl {50};\n";
    Bowl ranniBowl {50};   //#c

    std::cout << "Bowl bigManBowl {ranniBowl};\n";
    Bowl bigManBowl {ranniBowl};   //#d

    std::cout << "Bowl spareBowl = ranniBowl;\n";
    Bowl spareBowl = ranniBowl;   //#e

    std::cout << "spareBowl = misatoBowl;\n";
    spareBowl = misatoBowl;   //#f

    std::cout << "Bowl notABowl();\n";
    Bowl notABowl();   //#g
    std::cout << "  nothing ran: that line declared a function\n";

    std::cout << penPenBowl.grams + bigManBowl.grams + spareBowl.grams << '\n';
    return 0;
}
