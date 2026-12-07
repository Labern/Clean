// Build:  clang++ -std=c++20 03_names.cpp -o 03_names
#include <iostream>   // std::cout: prints text to the terminal

namespace paradox   //#ns
{   //#ns
    int catsInHouse {4};   //#ns

    namespace kitchen   //#nested
    {   //#nested
        int bowlsOnFloor {4};   //#nested
    }   //#nested
}   //#ns

namespace   //#unnamed
{   //#unnamed
    int onlyThisFileSeesMe {1};   //#unnamed
}   //#unnamed

class Cat
{
public:
    static int count;

    int lives();   //#memberdecl
};

int Cat::count {4};   //#staticdef

int Cat::lives()   //#memberdef
{   //#memberdef
    return 9;   //#memberdef
}   //#memberdef

int catsInHouse {99};

int main()
{
    int catsInHouse {2};   //#shadow

    std::cout << catsInHouse << '\n';   //#local
    std::cout << ::catsInHouse << '\n';   //#global
    std::cout << paradox::catsInHouse << '\n';   //#nsuse
    std::cout << paradox::kitchen::bowlsOnFloor << '\n';   //#nesteduse

    namespace house = paradox::kitchen;   //#nsalias
    std::cout << house::bowlsOnFloor << '\n';   //#aliasuse

    Cat misato;
    std::cout << Cat::count << ' ' << misato.lives() << ' ' << onlyThisFileSeesMe << '\n';   //#classscope
    return 0;
}
