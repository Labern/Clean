// Build:  clang++ -std=c++20 05_classes.cpp -o 05_classes
#include <iostream>   // std::cout: prints text to the terminal
#include <string>     // std::string: text that owns its own memory

class Cat
{
private:   //#private
    std::string name_;   //#member
    int gramsEaten_ {0};   //#defaultmember
    static int catCount_;   //#staticmember

public:   //#public
    explicit Cat(std::string name)   //#ctor
        : name_ {name}   //#initlist
    {
        ++catCount_;
    }

    void eat(int grams)   //#memfn
    {
        this->gramsEaten_ = this->gramsEaten_ + grams;   //#this
    }

    int gramsEaten() const   //#constfn
    {
        return gramsEaten_;
    }

    static int count()   //#staticfn
    {
        return catCount_;
    }
};

int Cat::catCount_ {0};

struct Meal   //#struct
{   //#struct
    int grams;   //#struct
    int hourOfDay;   //#struct
};   //#struct

int main()
{
    Cat misato {"Misato"};   //#make
    Cat penPen {"Pen Pen"};

    misato.eat(40);   //#call
    const Cat& readOnlyMisato {misato};
    int eatenSoFar {readOnlyMisato.gramsEaten()};   //#constcall
    int howManyCats {Cat::count()};   //#staticcall

    Meal breakfast {40, 7};   //#aggregate
    breakfast.grams = 45;   //#structuse

    std::cout << eatenSoFar << " grams, " << howManyCats << " cats, breakfast "
              << breakfast.grams << " grams at " << breakfast.hourOfDay << '\n';
    penPen.eat(30);
    return 0;
}
