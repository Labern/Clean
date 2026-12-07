// Build:  clang++ -std=c++20 04_references.cpp -o 04_references
#include <iostream>   // std::cout: prints text to the terminal

struct Cat
{
    const char* name;
    int gramsEaten;
};

void feed(Cat& catToFeed, int grams)   //#byref
{
    catToFeed.gramsEaten = catToFeed.gramsEaten + grams;
}

void show(const Cat& catToShow)   //#constref
{
    std::cout << catToShow.name << " has eaten " << catToShow.gramsEaten << " grams\n";
}

int gramsAfterSnack(Cat catCopy)   //#byvalue
{
    catCopy.gramsEaten = catCopy.gramsEaten + 10;
    return catCopy.gramsEaten;
}

int main()
{
    Cat misato {"Misato", 0};

    feed(misato, 40);   //#byrefuse
    show(misato);   //#constrefuse
    int withSnack {gramsAfterSnack(misato)};   //#byvalueuse

    Cat& alsoMisato {misato};   //#ref
    alsoMisato.gramsEaten = 45;   //#refuse

    Cat* catOnTheSofa {&misato};   //#ptr
    catOnTheSofa->gramsEaten = 50;   //#arrow
    (*catOnTheSofa).gramsEaten = 55;   //#deref

    Cat* catInTheGarden {nullptr};   //#nullptr
    if (catInTheGarden == nullptr)   //#nullcheck
    {   //#nullcheck
        std::cout << "no cat in the garden\n";   //#nullcheck
    }   //#nullcheck

    const Cat* lookButDoNotFeed {&misato};   //#ptrtoconst
    Cat* const alwaysMisato {&misato};   //#constptr

    Cat* visitingCat {new Cat {"Visitor", 0}};   //#new
    delete visitingCat;   //#delete

    int* mealGrams {new int [3] {40, 35, 50}};   //#newarr
    delete[] mealGrams;   //#delarr

    show(misato);
    std::cout << withSnack << ' ' << lookButDoNotFeed->gramsEaten << ' ' << alwaysMisato->name << '\n';
    return 0;
}
