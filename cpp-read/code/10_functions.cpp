// Build:  clang++ -std=c++20 10_functions.cpp -o 10_functions
#include <functional>   // std::function: a box that can hold any callable thing with a given shape
#include <iostream>     // std::cout: prints text to the terminal

bool isHungry(int gramsEaten)
{
    return gramsEaten < 100;
}

struct AteMoreThan
{
    int limit;

    bool
    operator()(int gramsEaten) const
    {
        return gramsEaten > limit;
    }
};

int main()
{
    bool (*check)(int) {isHungry};
    bool misatoIsHungry {check(40)};

    int dailyTarget {120};
    auto isFull = [dailyTarget](int gramsEaten)
    {
        return gramsEaten >= dailyTarget;
    };
    bool penPenIsFull {isFull(130)};

    int mealsServed {0};
    auto serveMeal = [&mealsServed]()
    {
        ++mealsServed;
    };
    serveMeal();
    serveMeal();

    auto nextTicket = [ticket = 0]() mutable
    {
        ++ticket;
        return ticket;
    };
    nextTicket();
    int secondTicket {nextTicket()};

    std::function<bool(int)> feedingRule {isFull};
    feedingRule = isHungry;
    bool ruleSaysYes {feedingRule(40)};

    AteMoreThan ateMoreThanFifty {50};
    bool ranniAteWell {ateMoreThanFifty(80)};

    std::cout << misatoIsHungry << penPenIsFull << ruleSaysYes << ranniAteWell
              << ' ' << mealsServed << ' ' << secondTicket << '\n';
    return 0;
}
