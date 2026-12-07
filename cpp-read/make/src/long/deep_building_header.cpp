// Build:  clang++ -std=c++20 deep_building_header.cpp -o deep_building_header
#include <iostream>   // std::cout: prints text to the terminal

int gramsPerMeal(int gramsPerDay, int mealsEachDay);   //#declaration

class Cat;   //#forward

inline int mealsPerDay()   //#inlinefn
{
    return 3;
}

inline int catsFedToday {0};   //#inlinevar

constexpr int maximumCats {4};   //#constexpr

template<typename T>
T larger(T first, T second)   //#template
{
    if (first < second)
    {
        return second;
    }
    return first;
}

void feed(const Cat& cat);   //#usesforward

class Cat   //#classdef
{
public:
    int lives() const
    {
        return 9;
    }
};

int gramsPerMeal(int gramsPerDay, int mealsEachDay)   //#definition
{
    return gramsPerDay / mealsEachDay;
}

void feed(const Cat& cat)
{
    catsFedToday = catsFedToday + 1;
    std::cout << "fed a cat with " << cat.lives() << " lives\n";
}

int main()
{
    Cat misato;
    feed(misato);
    std::cout << gramsPerMeal(120, mealsPerDay()) << ' ' << larger(maximumCats, catsFedToday) << '\n';
    return 0;
}
