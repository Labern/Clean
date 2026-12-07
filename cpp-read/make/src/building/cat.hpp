// The header: what other files are allowed to know about a Cat.
#ifndef PARADOX_CAT_HPP   //#guard
#define PARADOX_CAT_HPP   //#guard

#include <string>   // std::string: text that owns its own memory

#define MEALS_PER_DAY 3   //#macro

extern int catsFedToday;   //#extern

class Cat
{
private:
    std::string name_;

public:
    explicit Cat(std::string name);   //#declare

    void feed();
};

inline int gramsPerMeal(int gramsPerDay)   //#inline
{   //#inline
    return gramsPerDay / MEALS_PER_DAY;   //#inline
}   //#inline

#endif   //#guard
