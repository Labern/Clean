// Build:  clang++ -std=c++20 deep_references_values.cpp -o deep_references_values
#include <iostream>   // std::cout: prints text to the terminal
#include <string>     // std::string: text that owns its own memory
#include <utility>    // std::move: marks an object as one whose insides may be taken

void describe(const std::string& name)   //#lvalueoverload
{
    std::cout << "  has a name and will be used again: " << name << '\n';
}

void describe(std::string&& name)   //#rvalueoverload
{
    std::cout << "  about to disappear: " << name << '\n';
}

std::string makeName()
{
    return "Ranni";
}

int main()
{
    std::string kitten {"Misato"};

    std::cout << "describe(kitten);\n";
    describe(kitten);   //#named

    std::cout << "describe(makeName());\n";
    describe(makeName());   //#temporary

    std::cout << "describe(kitten + \" the kitten\");\n";
    describe(kitten + " the kitten");   //#expression

    std::cout << "describe(std::move(kitten));\n";
    describe(std::move(kitten));   //#moved

    std::cout << "kitten is still here: " << kitten << '\n';   //#still
    return 0;
}
