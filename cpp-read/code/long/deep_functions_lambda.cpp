// Build:  clang++ -std=c++20 deep_functions_lambda.cpp -o deep_functions_lambda
#include <iostream>   // std::cout: prints text to the terminal

struct AtLeast
{
    int minimumGrams;

    bool
    operator()(int gramsEaten) const
    {
        return gramsEaten >= minimumGrams;
    }
};

int main()
{
    int dailyTarget {100};

    AtLeast handWritten {dailyTarget};
    auto asLambda {[dailyTarget](int gramsEaten)
    {
        return gramsEaten >= dailyTarget;
    }};

    std::cout << handWritten(120) << asLambda(120) << handWritten(80) << asLambda(80) << '\n';

    dailyTarget = 200;
    std::cout << asLambda(120) << '\n';

    auto byReference {[&dailyTarget](int gramsEaten)
    {
        return gramsEaten >= dailyTarget;
    }};
    std::cout << byReference(120) << '\n';

    auto noCapture {[](int gramsEaten)
    {
        return gramsEaten > 0;
    }};
    bool (*plainPointer)(int) {noCapture};

    std::cout << sizeof(asLambda) << ' ' << sizeof(byReference) << ' ' << sizeof(noCapture) << ' '
              << plainPointer(5) << '\n';
    return 0;
}
