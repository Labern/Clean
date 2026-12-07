// Build:  clang++ -std=c++20 deep_special_self.cpp -o deep_special_self
#include <iostream>   // std::cout: prints text to the terminal
#include <utility>    // std::swap: exchanges two values

class Bowl
{
private:
    int* grams_;

public:
    explicit Bowl(int startingGrams)
        : grams_ {new int {startingGrams}}
    {
    }

    Bowl(const Bowl& other)
        : grams_ {new int {*other.grams_}}
    {
    }

    ~Bowl()
    {
        delete grams_;
    }

    void swapWith(Bowl& other)   //#swap
    {
        std::swap(grams_, other.grams_);
    }

    Bowl&
    operator=(const Bowl& other)   //#assign
    {
        if (this == &other)   //#selfcheck
        {
            return *this;
        }
        Bowl copyOfOther {other};   //#copyfirst
        swapWith(copyOfOther);   //#thenswap
        return *this;
    }   //#olddies

    int grams() const
    {
        return *grams_;
    }
};

int main()
{
    Bowl misatoBowl {50};
    Bowl penPenBowl {70};
    Bowl& alsoMisatoBowl {misatoBowl};

    misatoBowl = alsoMisatoBowl;   //#self
    std::cout << misatoBowl.grams() << '\n';

    misatoBowl = penPenBowl;   //#normal
    std::cout << misatoBowl.grams() << ' ' << penPenBowl.grams() << '\n';

    Bowl ranniBowl {30};
    ranniBowl = misatoBowl = penPenBowl;   //#chain
    std::cout << ranniBowl.grams() << '\n';
    return 0;
}
