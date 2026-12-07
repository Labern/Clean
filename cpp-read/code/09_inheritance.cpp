// Build:  clang++ -std=c++20 09_inheritance.cpp -o 09_inheritance
#include <iostream>   // std::cout: prints text to the terminal

class Car
{
protected:
    int rangeMiles_ {0};

public:
    virtual ~Car() = default;

    virtual void refuel() = 0;

    virtual int wheels() const
    {
        return 4;
    }

    int range() const
    {
        return rangeMiles_;
    }
};

class ModelS final : public Car
{
public:
    void refuel() override
    {
        rangeMiles_ = 320;
        std::cout << "  Model S: plugged into the Wall Connector\n";
    }
};

class E92 : public Car
{
public:
    void refuel() override
    {
        rangeMiles_ = 380;
        std::cout << "  E92: filled with petrol\n";
    }

    void warmTheEngine()
    {
        std::cout << "  E92: straight six warming up\n";
    }
};

void fillUp(Car& anyCar)
{
    anyCar.refuel();
    std::cout << "  range now " << anyCar.range() << " miles on " << anyCar.wheels() << " wheels\n";
}

int main()
{
    ModelS tesla;
    E92 bmw;

    fillUp(tesla);
    fillUp(bmw);

    Car* carInTheGarage {&bmw};
    E92* asBmw {dynamic_cast<E92*>(carInTheGarage)};
    if (asBmw != nullptr)
    {
        asBmw->warmTheEngine();
    }

    ModelS* asTesla {dynamic_cast<ModelS*>(carInTheGarage)};
    if (asTesla == nullptr)
    {
        std::cout << "  the car in the garage is not a Model S\n";
    }
    return 0;
}
