// Build:  clang++ -std=c++20 templates.cpp -o templates
#include <concepts>      // std::integral, std::floating_point: named requirements on a type
#include <iostream>      // std::cout: prints text to the terminal
#include <type_traits>   // std::is_integral_v: a compile-time question about a type

template<typename T>
T larger(T first, T second)
{
    if (first > second)
    {
        return first;
    }
    return second;
}

template<typename T>
class Pair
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

template<typename T>
T Pair<T>::first() const
{
    return first_;
}

template<std::integral T>
T half(T wholeNumber)
{
    return wholeNumber / 2;
}

template<typename T>
    requires std::floating_point<T>
T half(T fraction)
{
    return fraction / 2;
}

template<typename... Parts>
int howMany(Parts... parts)
{
    return sizeof...(parts);
}

template<typename T>
const char* kindOf(T)
{
    if constexpr (std::is_integral_v<T>)
    {
        return "a whole number";
    }
    else
    {
        return "not a whole number";
    }
}

template<typename T, int size>
class FixedShelf
{
private:
    T items_[size] {};

public:
    int capacity() const
    {
        return size;
    }
};

template<>
const char* kindOf<bool>(bool)
{
    return "a yes or no";
}

int main()
{
    int moreGrams {larger(40, 55)};
    double longerLap {larger<double>(91, 92.4)};

    Pair<int> mealTimes {7, 18};
    Pair lapTimes {91.8, 92.4};

    int halfBowl {half(50)};
    double halfLitre {half(1.0)};
    int partCount {howMany(1, 2.5, "three")};
    FixedShelf<int, 4> bowlShelf;

    std::cout << moreGrams << ' ' << longerLap << ' ' << mealTimes.first() << ' '
              << lapTimes.second() << ' ' << halfBowl << ' ' << halfLitre << ' '
              << partCount << ' ' << bowlShelf.capacity() << '\n';
    std::cout << kindOf(7) << ", " << kindOf(7.5) << ", " << kindOf(true) << '\n';
    return 0;
}
