// Build:  clang++ -std=c++20 03_names.cpp -o 03_names
#include <iostream>   // std::cout: prints text to the terminal

namespace paradox
{
    int catsInHouse {4};

    namespace kitchen
    {
        int bowlsOnFloor {4};
    }
}

namespace
{
    int onlyThisFileSeesMe {1};
}

class Cat
{
public:
    static int count;

    int lives();
};

int Cat::count {4};

int Cat::lives()
{
    return 9;
}

int catsInHouse {99};

int main()
{
    int catsInHouse {2};

    std::cout << catsInHouse << '\n';
    std::cout << ::catsInHouse << '\n';
    std::cout << paradox::catsInHouse << '\n';
    std::cout << paradox::kitchen::bowlsOnFloor << '\n';

    namespace house = paradox::kitchen;
    std::cout << house::bowlsOnFloor << '\n';

    Cat misato;
    std::cout << Cat::count << ' ' << misato.lives() << ' ' << onlyThisFileSeesMe << '\n';
    return 0;
}
