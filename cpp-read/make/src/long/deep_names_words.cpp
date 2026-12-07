// Build:  clang++ -std=c++20 deep_names_words.cpp -o deep_names_words
#include <iostream>   // std::cout: prints text to the terminal
#include <vector>     // std::vector: a growable array

namespace paradox::garage
{
    int carsParked {2};
}

namespace
{
    int onlyThisFile {1};   //#unnamed
}

static int alsoOnlyThisFile {1};   //#staticfile

int nextTicket()
{
    static int lastTicket {0};   //#staticlocal
    lastTicket = lastTicket + 1;
    return lastTicket;
}

class Cat
{
public:
    static int catsMade;   //#staticmember
    using Grams = int;   //#alias

    Cat()
    {
        catsMade = catsMade + 1;
    }
};

int Cat::catsMade {0};   //#staticdef

int main()
{
    using std::cout;   //#usingdecl
    namespace garage = paradox::garage;   //#nsalias
    using LapList = std::vector<int>;   //#typealias

    LapList laps {91800, 92400};
    Cat misato;
    Cat penPen;
    Cat::Grams breakfast {40};

    cout << nextTicket() << ' ' << nextTicket() << ' ' << nextTicket() << '\n';
    cout << Cat::catsMade << ' ' << garage::carsParked << ' ' << laps.size() << ' '
         << breakfast << ' ' << onlyThisFile + alsoOnlyThisFile << '\n';
    return 0;
}
