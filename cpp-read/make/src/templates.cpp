// Build:  clang++ -std=c++20 templates.cpp -o templates
#include <concepts>      // std::integral, std::floating_point: named requirements on a type
#include <iostream>      // std::cout: prints text to the terminal
#include <type_traits>   // std::is_integral_v: a compile-time question about a type

template<typename T>   //#fntemplate
T larger(T first, T second)   //#fntemplate
{
    if (first > second)
    {
        return first;
    }
    return second;
}

template<typename T>   //#classtemplate
class Pair   //#classtemplate
{
private:
    T first_;
    T second_;

public:
    Pair(T first, T second)
        : first_ {first}
        , second_ {second}
    {}

    T first() const;

    T second() const
    {
        return second_;
    }
};

template<typename T>   //#outside
T Pair<T>::first() const   //#outside
{
    return first_;
}

template<std::integral T>   //#concept
T half(T wholeNumber)   //#concept
{
    return wholeNumber / 2;
}

template<typename T>   //#requires
    requires std::floating_point<T>   //#requires
T half(T fraction)   //#requires
{
    return fraction / 2;
}

template<typename... Parts>   //#variadic
int howMany(Parts... parts)   //#variadic
{
    return sizeof...(parts);
}

template<typename T>
const char* kindOf(T)
{
    if constexpr (std::is_integral_v<T>)   //#ifconstexpr
    {
        return "a whole number";
    }
    else
    {
        return "not a whole number";
    }
}

template<typename T, int size>   //#nontype
class FixedShelf   //#nontype
{
private:
    T items_[size] {};

public:
    int capacity() const
    {
        return size;
    }
};

template<>   //#special
const char* kindOf<bool>(bool)   //#special
{
    return "a yes or no";
}

int main()
{
    int moreGrams {larger(40, 55)};   //#deduce
    double longerLap {larger<double>(91, 92.4)};   //#explicit

    Pair<int> mealTimes {7, 18};   //#useclass
    Pair lapTimes {91.8, 92.4};   //#ctad

    int halfBowl {half(50)};   //#useconcept
    double halfLitre {half(1.0)};   //#userequires
    int partCount {howMany(1, 2.5, "three")};   //#usevariadic
    FixedShelf<int, 4> bowlShelf;   //#usenontype

    std::cout << moreGrams << ' ' << longerLap << ' ' << mealTimes.first() << ' '
              << lapTimes.second() << ' ' << halfBowl << ' ' << halfLitre << ' '
              << partCount << ' ' << bowlShelf.capacity() << '\n';
    std::cout << kindOf(7) << ", " << kindOf(7.5) << ", " << kindOf(true) << '\n';   //#useifconstexpr
    return 0;
}
