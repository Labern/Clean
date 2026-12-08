// Build:  clang++ -std=c++20 07_pointers.cpp -o 07_pointers
#include <iostream>   // std::cout: prints text to the terminal
#include <string>     // std::string: text that looks after its own memory

struct Cat
{
    std::string name;
    int gramsEaten;
};

int main()
{
    Cat misato {"Misato", 0};
    Cat penPen {"Pen Pen", 0};

    Cat* catAtTheBowl {&misato};
    catAtTheBowl->gramsEaten = 30;
    (*catAtTheBowl).gramsEaten = 35;

    catAtTheBowl = &penPen;
    catAtTheBowl->gramsEaten = 20;

    Cat& sameCatAsMisato {misato};
    sameCatAsMisato.gramsEaten = 40;

    const Cat* catToLookAt {&penPen};
    Cat* const ownerOfTheBowl {&misato};
    ownerOfTheBowl->gramsEaten = 45;

    catAtTheBowl = nullptr;
    if (catAtTheBowl == nullptr)
    {
        std::cout << "nobody is at the bowl\n";
    }

    std::cout << misato.name << " ate " << misato.gramsEaten << "\n";
    std::cout << catToLookAt->name << " ate " << catToLookAt->gramsEaten << "\n";
    std::cout << "a pointer is " << sizeof(catAtTheBowl) << " bytes\n";
    return 0;
}
