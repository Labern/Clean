// Build:  clang++ -std=c++20 deep_inheritance_traps.cpp -o deep_inheritance_traps
#include <iostream>   // std::cout: prints text to the terminal
#include <memory>     // std::unique_ptr and std::make_unique: one owner for a heap object

class Car
{
public:
    Car()
    {
        std::cout << "  Car constructor, sound is: " << sound() << '\n';   //#ctorcall
    }

    Car(const Car& other) = default;

    virtual ~Car()   //#virtualdtor
    {
        std::cout << "  Car destructor\n";
    }

    virtual const char* sound() const
    {
        return "generic hum";
    }
};

class E92 : public Car
{
public:
    E92()
    {
        std::cout << "  E92 constructor, sound is: " << sound() << '\n';   //#derivedctor
    }

    ~E92() override
    {
        std::cout << "  E92 destructor\n";
    }

    const char* sound() const override
    {
        return "straight six";
    }
};

void describeByValue(Car carCopy)   //#byvalue
{
    std::cout << "  by value: " << carCopy.sound() << '\n';
}

void describeByReference(const Car& anyCar)   //#byref
{
    std::cout << "  by reference: " << anyCar.sound() << '\n';
}

int main()
{
    std::cout << "E92 coupe;\n";
    E92 coupe;   //#order

    std::cout << "describeByValue(coupe);\n";
    describeByValue(coupe);   //#slice

    std::cout << "describeByReference(coupe);\n";
    describeByReference(coupe);   //#whole

    std::cout << "a unique_ptr<Car> that owns an E92\n";
    {
        std::unique_ptr<Car> inTheGarage {std::make_unique<E92>()};   //#owner
    }   //#ownerdies

    std::cout << "the closing brace of main\n";
    return 0;
}
