// Build:  clang++ -std=c++20 deep_templates_concepts.cpp -o deep_templates_concepts
#include <concepts>   // std::integral, std::floating_point: ready-made requirements on a type
#include <iostream>   // std::cout: prints text to the terminal

template<typename T>
concept Number = std::integral<T> || std::floating_point<T>;   //#concept

template<Number T>
T average(T first, T second)   //#constrained
{
    return (first + second) / 2;
}

constexpr int gramsPerDay(int mealsPerDay, int gramsPerMeal)   //#constexprfn
{
    return mealsPerDay * gramsPerMeal;
}

constexpr int kittenDailyGrams {gramsPerDay(3, 40)};   //#compiletime
static_assert(kittenDailyGrams == 120, "three meals of forty grams is 120");   //#assert

int main()
{
    int weekOfMeals [kittenDailyGrams / 40 * 7] {};   //#arraysize

    std::cout << average(40, 50) << ' ' << average(91.8, 92.4) << '\n';   //#use
    // std::cout << average("Misato", "Pen Pen");      does not compile: text is not a Number   //#refused

    int mealsToday {4};
    std::cout << gramsPerDay(mealsToday, 35) << ' ' << sizeof(weekOfMeals) / sizeof(int) << '\n';   //#runtime
    return 0;
}
