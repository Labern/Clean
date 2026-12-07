// Build:  clang++ -std=c++20 deep_dialects_six.cpp -o deep_dialects_six
#include <algorithm>   // std::count_if and std::ranges::count_if: count the elements that satisfy a rule
#include <cstdio>      // std::printf: C's print function
#include <iostream>    // std::cout: prints text to the terminal
#include <vector>      // std::vector: a growable array

int countHungryCStyle(const int* grams, int count)   //#c
{
    int hungry = 0;
    int i;
    for (i = 0; i < count; i++)
    {
        if (grams[i] < 100)
        {
            hungry++;
        }
    }
    return hungry;
}

int countHungryOlder(const std::vector<int>& grams)   //#older
{
    int hungry = 0;
    for (std::vector<int>::const_iterator it = grams.begin(); it != grams.end(); ++it)
    {
        if (*it < 100)
        {
            ++hungry;
        }
    }
    return hungry;
}

int countHungryEleven(const std::vector<int>& grams)   //#eleven
{
    int hungry {0};
    for (int eaten : grams)
    {
        if (eaten < 100)
        {
            hungry = hungry + 1;
        }
    }
    return hungry;
}

auto countHungryAlgorithm(const std::vector<int>& grams)   //#algorithm
{
    return std::count_if(grams.begin(), grams.end(), [](int eaten)
    {
        return eaten < 100;
    });
}

auto countHungryTwenty(const std::vector<int>& grams)   //#twenty
{
    return std::ranges::count_if(grams, [](int eaten)
    {
        return eaten < 100;
    });
}

int main()
{
    std::vector<int> gramsEaten {125, 80, 140, 95};

    std::printf("%d ", countHungryCStyle(gramsEaten.data(), static_cast<int>(gramsEaten.size())));
    std::cout << countHungryOlder(gramsEaten) << ' ' << countHungryEleven(gramsEaten) << ' '
              << countHungryAlgorithm(gramsEaten) << ' ' << countHungryTwenty(gramsEaten) << '\n';
    return 0;
}
