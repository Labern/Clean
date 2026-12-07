// Build:  clang++ -std=c++20 05_classes.cpp -o 05_classes
#include <iostream>   // std::cout: prints text to the terminal
#include <string>     // std::string: text that owns its own memory

class Cat
{
private:
    std::string name_;
    int gramsEaten_ {0};
    static int catCount_;

public:
    explicit Cat(std::string name)
        : name_ {name}
    {
        ++catCount_;
    }

    void eat(int grams)
    {
        this->gramsEaten_ = this->gramsEaten_ + grams;
    }

    int gramsEaten() const
    {
        return gramsEaten_;
    }

    static int count()
    {
        return catCount_;
    }
};

int Cat::catCount_ {0};

struct Meal
{
    int grams;
    int hourOfDay;
};

int main()
{
    Cat misato {"Misato"};
    Cat penPen {"Pen Pen"};

    misato.eat(40);
    const Cat& readOnlyMisato {misato};
    int eatenSoFar {readOnlyMisato.gramsEaten()};
    int howManyCats {Cat::count()};

    Meal breakfast {40, 7};
    breakfast.grams = 45;

    std::cout << eatenSoFar << " grams, " << howManyCats << " cats, breakfast "
              << breakfast.grams << " grams at " << breakfast.hourOfDay << '\n';
    penPen.eat(30);
    return 0;
}
