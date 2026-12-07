// Build:  clang++ -std=c++20 bowl_move.cpp -o bowl_move
#include <iostream>   // std::cout: prints text to the terminal
#include <utility>    // std::move: marks an object as one whose insides may be taken

class Bowl
{
private:
    int* grams;   // address of one int on the heap: the food in this bowl

public:
    explicit Bowl(int startingGrams)
        : grams {new int {startingGrams}}
    {}

    Bowl(Bowl&& dying)   //#movector
        : grams {dying.grams}   //#movector
    {   //#movector
        dying.grams = nullptr;   //#movector
    }   //#movector

    Bowl&   //#moveassign
    operator=(Bowl&& dying)   //#moveassign
    {
        delete grams;
        grams = dying.grams;
        dying.grams = nullptr;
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

Bowl fill(int startingGrams)
{
    Bowl freshBowl {startingGrams};
    return freshBowl;
}

int main()
{
    Bowl misatoBowl {fill(50)};
    Bowl ranniBowl {std::move(misatoBowl)};   //#usemovector
    Bowl penPenBowl {70};

    penPenBowl = Bowl {90};   //#usemoveassign

    std::cout << "Ranni's bowl:   " << ranniBowl.gramsLeft() << " grams\n";
    std::cout << "Pen Pen's bowl: " << penPenBowl.gramsLeft() << " grams\n";
    return 0;
}
