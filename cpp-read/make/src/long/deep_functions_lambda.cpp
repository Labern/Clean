// Build:  clang++ -std=c++20 deep_functions_lambda.cpp -o deep_functions_lambda
#include <iostream>   // std::cout: prints text to the terminal

struct AtLeast   //#byhand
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

    AtLeast handWritten {dailyTarget};   //#makebyhand
    auto asLambda {[dailyTarget](int gramsEaten)   //#lambda
    {
        return gramsEaten >= dailyTarget;
    }};

    std::cout << handWritten(120) << asLambda(120) << handWritten(80) << asLambda(80) << '\n';   //#same

    dailyTarget = 200;   //#changed
    std::cout << asLambda(120) << '\n';   //#stillold

    auto byReference {[&dailyTarget](int gramsEaten)   //#reflambda
    {
        return gramsEaten >= dailyTarget;
    }};
    std::cout << byReference(120) << '\n';   //#seesnew

    auto noCapture {[](int gramsEaten)   //#empty
    {
        return gramsEaten > 0;
    }};
    bool (*plainPointer)(int) {noCapture};   //#decay

    std::cout << sizeof(asLambda) << ' ' << sizeof(byReference) << ' ' << sizeof(noCapture) << ' '
              << plainPointer(5) << '\n';   //#sizes
    return 0;
}
