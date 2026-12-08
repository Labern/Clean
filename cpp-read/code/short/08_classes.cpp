// Build:  clang++ -std=c++20 08_classes.cpp -o 08_classes
#include <iostream>   // std::cout: prints text to the terminal

class Bowl
{
public:
    explicit Bowl(int capacityInGrams)
        : capacityInGrams_ {capacityInGrams}
    {
        ++bowlsMade_;
    }

    bool add(int grams)
    {
        if (grams < 0 || gramsInBowl_ + grams > capacityInGrams_)
        {
            return false;
        }
        this->gramsInBowl_ = this->gramsInBowl_ + grams;
        return true;
    }

    int gramsInBowl() const
    {
        return gramsInBowl_;
    }

    static int bowlsMade();

private:
    int capacityInGrams_;
    int gramsInBowl_ {0};
    static int bowlsMade_;
};

int Bowl::bowlsMade_ {0};

int Bowl::bowlsMade()
{
    return bowlsMade_;
}

void report(const Bowl& bowlToReport)
{
    std::cout << bowlToReport.gramsInBowl() << " grams in the bowl\n";
}

int main()
{
    Bowl kittenBowl {200};
    kittenBowl.add(120);
    bool hugeRefillAccepted {kittenBowl.add(500)};
    report(kittenBowl);
    std::cout << "the 500 gram refill was accepted: " << hugeRefillAccepted << "\n";

    Bowl adultBowl {300};
    adultBowl.add(150);
    std::cout << Bowl::bowlsMade() << " bowls made\n";
    return 0;
}
