// The source file: the bodies. Compiled once, into cat.o.
#include "cat.hpp"

#include <iostream>   // std::cout: prints text to the terminal

int catsFedToday {0};

Cat::Cat(std::string name)
    : name_ {name}
{}

void Cat::feed()
{
    ++catsFedToday;
    std::cout << name_ << " fed\n";
}
