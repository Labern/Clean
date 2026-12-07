// Build:  clang++ -std=c++20 deep_reading_declarations.cpp -o deep_reading_declarations
#include <iostream>   // std::cout: prints text to the terminal

struct Cat
{
    const char* name;
    int gramsEaten;
};

bool isHungry(int gramsEaten)
{
    return gramsEaten < 100;
}

int main()
{
    Cat misato {"Misato", 40};
    Cat penPen {"Pen Pen", 120};

    Cat* oneCat {&misato};   //#ptr
    const Cat* catToRead {&misato};   //#ptrconst
    Cat* const alwaysPenPen {&penPen};   //#constptr
    Cat kittens [2] {misato, penPen};   //#array
    Cat* kittenAddresses [2] {&misato, &penPen};   //#arrayptr
    Cat (*wholeArray) [2] {&kittens};   //#ptrarray
    bool (*hungerCheck)(int) {isHungry};   //#fnptr
    Cat& sameAsMisato {misato};   //#ref

    std::cout << oneCat->name << ' ' << catToRead->gramsEaten << ' ' << alwaysPenPen->name << '\n';
    std::cout << kittens[1].name << ' ' << kittenAddresses[0]->name << ' ' << (*wholeArray)[1].name << '\n';
    std::cout << hungerCheck(sameAsMisato.gramsEaten) << '\n';
    return 0;
}
