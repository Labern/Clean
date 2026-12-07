// Build:  clang++ -std=c++20 deep_names_words.cpp -o deep_names_words
#include <iostream>   // std::cout: prints text to the terminal
#include <vector>     // std::vector: a growable array

namespace paradox::garage
{
    int carsParked {2};
}

namespace
{
    int onlyThisFile {1};
}

static int alsoOnlyThisFile {1};

int nextTicket()
{
    static int lastTicket {0};
    lastTicket = lastTicket + 1;
    return lastTicket;
}

class Cat
{
public:
    static int catsMade;
    using Grams = int;

    Cat()
    {
        catsMade = catsMade + 1;
    }
};

int Cat::catsMade {0};

int main()
{
    using std::cout;
    namespace garage = paradox::garage;
    using LapList = std::vector<int>;

    LapList laps {91800, 92400};
    Cat misato;
    Cat penPen;
    Cat::Grams breakfast {40};

    cout << nextTicket() << ' ' << nextTicket() << ' ' << nextTicket() << '\n';
    cout << Cat::catsMade << ' ' << garage::carsParked << ' ' << laps.size() << ' '
         << breakfast << ' ' << onlyThisFile + alsoOnlyThisFile << '\n';
    return 0;
}
