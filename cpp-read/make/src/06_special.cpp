// Build:  clang++ -std=c++20 06_special.cpp -o 06_special
#include <iostream>   // std::cout: prints text to the terminal

class Bowl
{
private:
    int* grams;   // address of one int on the heap: the food in this bowl

public:
    Bowl()   //#default
        : grams {new int {0}}
    {}

    explicit Bowl(int startingGrams)
        : grams {new int {startingGrams}}
    {}

    Bowl(const Bowl& other)   //#copyctor
        : grams {new int {*other.grams}}
    {}

    Bowl&   //#copyassign
    operator=(const Bowl& other)   //#copyassign
    {
        int* newGrams {new int {*other.grams}};
        delete grams;
        grams = newGrams;
        return *this;
    }

    ~Bowl()   //#dtor
    {   //#dtor
        delete grams;   //#dtor
    }   //#dtor

    int gramsLeft() const
    {
        return *grams;
    }
};

struct Collar
{
    int lengthMillimetres {250};

    Collar() = default;   //#defaulted
    Collar(const Collar& other) = default;
};

class Microchip
{
private:
    long serialNumber;

public:
    explicit Microchip(long serial)
        : serialNumber {serial}
    {}

    Microchip(const Microchip& other) = delete;   //#deleted

    Microchip&
    operator=(const Microchip& other) = delete;

    long serial() const
    {
        return serialNumber;
    }
};

int main()
{
    Bowl emptyBowl;   //#usedefault
    Bowl misatoBowl {50};
    Bowl penPenBowl {misatoBowl};   //#usecopy
    Bowl ranniBowl = misatoBowl;   //#usecopyinit
    emptyBowl = misatoBowl;   //#useassign

    Collar redCollar;
    Collar spareCollar {redCollar};   //#usedefaulted

    Microchip misatoChip {985112004};
    // Microchip forgedChip {misatoChip};   would not compile: copying is deleted

    std::cout << emptyBowl.gramsLeft() << ' ' << penPenBowl.gramsLeft() << ' '
              << ranniBowl.gramsLeft() << ' ' << spareCollar.lengthMillimetres << ' '
              << misatoChip.serial() << '\n';
    return 0;
}   //#usedtor
