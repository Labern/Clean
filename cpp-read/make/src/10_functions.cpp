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
    operator()(int gramsEaten) const   //#functor
    {
        return gramsEaten > limit;
    }
};

int main()
{
    bool (*check)(int) {isHungry};   //#fnptr
    bool misatoIsHungry {check(40)};   //#fnptrcall

    int dailyTarget {120};
    auto isFull = [dailyTarget](int gramsEaten)   //#lambdaval
    {   //#lambdaval
        return gramsEaten >= dailyTarget;   //#lambdaval
    };   //#lambdaval
    bool penPenIsFull {isFull(130)};   //#lambdacall

    int mealsServed {0};
    auto serveMeal = [&mealsServed]()   //#lambdaref
    {   //#lambdaref
        ++mealsServed;   //#lambdaref
    };   //#lambdaref
    serveMeal();
    serveMeal();

    auto nextTicket = [ticket = 0]() mutable   //#mutable
    {   //#mutable
        ++ticket;   //#mutable
        return ticket;   //#mutable
    };   //#mutable
    nextTicket();
    int secondTicket {nextTicket()};

    std::function<bool(int)> feedingRule {isFull};   //#stdfunction
    feedingRule = isHungry;   //#reassign
    bool ruleSaysYes {feedingRule(40)};

    AteMoreThan ateMoreThanFifty {50};
    bool ranniAteWell {ateMoreThanFifty(80)};   //#usefunctor

    std::cout << misatoIsHungry << penPenIsFull << ruleSaysYes << ranniAteWell
              << ' ' << mealsServed << ' ' << secondTicket << '\n';
    return 0;
}
