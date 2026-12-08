// Build:  clang++ -std=c++20 11_inheritance.cpp -o 11_inheritance
#include <iostream>   // std::cout: prints text to the terminal
#include <string>     // std::string: text that looks after its own memory
#include <vector>     // std::vector: a row of values that can grow

class Car
{
public:
    explicit Car(std::string name)
        : name_ {name}
    {
    }

    virtual ~Car() = default;

    virtual std::string energySource() const = 0;

    virtual std::string describe() const
    {
        return name_ + " runs on " + energySource();
    }

protected:
    std::string name_;
};

class ModelS : public Car
{
public:
    ModelS()
        : Car {"Model S Performance"}
    {
    }

    std::string energySource() const override
    {
        return "electricity";
    }
};

class E92 : public Car
{
public:
    E92()
        : Car {"E92"}
    {
    }

    std::string energySource() const override
    {
        return "petrol";
    }

    std::string describe() const override
    {
        return Car::describe() + ", and the " + name_ + " needs a fuel station";
    }
};

void printCar(const Car& anyCar)
{
    std::cout << anyCar.describe() << "\n";
}

int main()
{
    ModelS theTesla {};
    E92 theBmw {};

    printCar(theTesla);
    printCar(theBmw);

    std::vector<const Car*> garage {&theTesla, &theBmw};
    for (const Car* parkedCar : garage)
    {
        std::cout << parkedCar->energySource() << "\n";
    }
    return 0;
}
