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

    void swapWith(Bowl& other)
    {
        std::swap(grams_, other.grams_);
    }

    Bowl&
    operator=(const Bowl& other)
    {
        if (this == &other)
        {
            return *this;
        }
        Bowl copyOfOther {other};
        swapWith(copyOfOther);
        return *this;
    }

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

    misatoBowl = alsoMisatoBowl;
    std::cout << misatoBowl.grams() << '\n';

    misatoBowl = penPenBowl;
    std::cout << misatoBowl.grams() << ' ' << penPenBowl.grams() << '\n';

    Bowl ranniBowl {30};
    ranniBowl = misatoBowl = penPenBowl;
    std::cout << ranniBowl.grams() << '\n';
    return 0;
}
