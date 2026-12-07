// Build:  clang++ -std=c++20 06_special.cpp -o 06_special
#include <iostream>   // std::cout: prints text to the terminal

class Bowl
{
private:
    int* grams;   // address of one int on the heap: the food in this bowl

public:
    Bowl()
        : grams {new int {0}}
    {}

    explicit Bowl(int startingGrams)
        : grams {new int {startingGrams}}
    {}

    Bowl(const Bowl& other)
        : grams {new int {*other.grams}}
    {}

    Bowl&
    operator=(const Bowl& other)
    {
        int* newGrams {new int {*other.grams}};
        delete grams;
        grams = newGrams;
        return *this;
    }

    ~Bowl()
    {
        delete grams;
    }

    int gramsLeft() const
    {
        return *grams;
    }
};

struct Collar
{
    int lengthMillimetres {250};

    Collar() = default;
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

    Microchip(const Microchip& other) = delete;

    Microchip&
    operator=(const Microchip& other) = delete;

    long serial() const
    {
        return serialNumber;
    }
};

int main()
{
    Bowl emptyBowl;
    Bowl misatoBowl {50};
    Bowl penPenBowl {misatoBowl};
    Bowl ranniBowl = misatoBowl;
    emptyBowl = misatoBowl;

    Collar redCollar;
    Collar spareCollar {redCollar};

    Microchip misatoChip {985112004};
    // Microchip forgedChip {misatoChip};   would not compile: copying is deleted

    std::cout << emptyBowl.gramsLeft() << ' ' << penPenBowl.gramsLeft() << ' '
              << ranniBowl.gramsLeft() << ' ' << spareCollar.lengthMillimetres << ' '
              << misatoChip.serial() << '\n';
    return 0;
}
