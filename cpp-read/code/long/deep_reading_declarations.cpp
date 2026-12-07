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

    Cat* oneCat {&misato};
    const Cat* catToRead {&misato};
    Cat* const alwaysPenPen {&penPen};
    Cat kittens [2] {misato, penPen};
    Cat* kittenAddresses [2] {&misato, &penPen};
    Cat (*wholeArray) [2] {&kittens};
    bool (*hungerCheck)(int) {isHungry};
    Cat& sameAsMisato {misato};

    std::cout << oneCat->name << ' ' << catToRead->gramsEaten << ' ' << alwaysPenPen->name << '\n';
    std::cout << kittens[1].name << ' ' << kittenAddresses[0]->name << ' ' << (*wholeArray)[1].name << '\n';
    std::cout << hungerCheck(sameAsMisato.gramsEaten) << '\n';
    return 0;
}
