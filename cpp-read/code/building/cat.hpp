// The header: what other files are allowed to know about a Cat.
#ifndef PARADOX_CAT_HPP
#define PARADOX_CAT_HPP

#include <string>   // std::string: text that owns its own memory

#define MEALS_PER_DAY 3

extern int catsFedToday;

class Cat
{
private:
    std::string name_;

public:
    explicit Cat(std::string name);

    void feed();
};

inline int gramsPerMeal(int gramsPerDay)
{
    return gramsPerDay / MEALS_PER_DAY;
}

#endif
