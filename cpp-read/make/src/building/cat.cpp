// The source file: the bodies. Compiled once, into cat.o.
#include "cat.hpp"   //#includeown

#include <iostream>   // std::cout: prints text to the terminal

int catsFedToday {0};   //#define

Cat::Cat(std::string name)   //#body
    : name_ {name}   //#body
{}   //#body

void Cat::feed()
{
    ++catsFedToday;
    std::cout << name_ << " fed\n";
}
