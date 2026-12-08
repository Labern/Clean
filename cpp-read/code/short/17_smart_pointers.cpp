// Build:  clang++ -std=c++20 17_smart_pointers.cpp -o 17_smart_pointers
#include <cstddef>    // std::size_t: the whole-number type used for sizes and positions
#include <iostream>   // std::cout: prints text to the terminal
#include <memory>     // std::unique_ptr, std::shared_ptr, std::make_unique, std::make_shared
#include <string>     // std::string: text that looks after its own memory
#include <utility>    // std::move: marks an object as one that may be emptied
#include <vector>     // std::vector: a row of values that can grow

struct Car
{
    std::string name;
};

void wash(const Car& carToWash)
{
    std::cout << "washing the " << carToWash.name << "\n";
}

class Garage
{
public:
    void take(std::unique_ptr<Car> arrivingCar)
    {
        cars_.push_back(std::move(arrivingCar));
    }

    std::size_t carsInside() const
    {
        return cars_.size();
    }

private:
    std::vector<std::unique_ptr<Car>> cars_;
};

int main()
{
    std::unique_ptr<Car> theTesla {std::make_unique<Car>("Model S Performance")};
    wash(*theTesla);

    Garage garage {};
    garage.take(std::move(theTesla));
    if (theTesla == nullptr)
    {
        std::cout << "theTesla no longer owns a car\n";
    }

    std::shared_ptr<Car> theBmw {std::make_shared<Car>("E92")};
    std::shared_ptr<Car> secondKey {theBmw};
    std::cout << "owners of the E92: " << theBmw.use_count() << "\n";
    secondKey.reset();
    std::cout << "owners of the E92: " << theBmw.use_count() << "\n";
    std::cout << garage.carsInside() << " car in the garage\n";
    return 0;
}
