// Build:  clang++ -std=c++20 04_references.cpp -o 04_references
#include <iostream>   // std::cout: prints text to the terminal

struct Cat
{
    const char* name;
    int gramsEaten;
};

void feed(Cat& catToFeed, int grams)
{
    catToFeed.gramsEaten = catToFeed.gramsEaten + grams;
}

void show(const Cat& catToShow)
{
    std::cout << catToShow.name << " has eaten " << catToShow.gramsEaten << " grams\n";
}

int gramsAfterSnack(Cat catCopy)
{
    catCopy.gramsEaten = catCopy.gramsEaten + 10;
    return catCopy.gramsEaten;
}

int main()
{
    Cat misato {"Misato", 0};

    feed(misato, 40);
    show(misato);
    int withSnack {gramsAfterSnack(misato)};

    Cat& alsoMisato {misato};
    alsoMisato.gramsEaten = 45;

    Cat* catOnTheSofa {&misato};
    catOnTheSofa->gramsEaten = 50;
    (*catOnTheSofa).gramsEaten = 55;

    Cat* catInTheGarden {nullptr};
    if (catInTheGarden == nullptr)
    {
        std::cout << "no cat in the garden\n";
    }

    const Cat* lookButDoNotFeed {&misato};
    Cat* const alwaysMisato {&misato};

    Cat* visitingCat {new Cat {"Visitor", 0}};
    delete visitingCat;

    int* mealGrams {new int [3] {40, 35, 50}};
    delete[] mealGrams;

    show(misato);
    std::cout << withSnack << ' ' << lookButDoNotFeed->gramsEaten << ' ' << alwaysMisato->name << '\n';
    return 0;
}
