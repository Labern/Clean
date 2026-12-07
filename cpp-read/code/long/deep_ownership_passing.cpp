// Build:  clang++ -std=c++20 deep_ownership_passing.cpp -o deep_ownership_passing
#include <iostream>   // std::cout: prints text to the terminal
#include <memory>     // std::unique_ptr and std::make_unique: one owner for a heap object
#include <string>     // std::string: text that owns its own memory
#include <utility>    // std::move: marks an object as one whose insides may be taken

struct Toy
{
    std::string name;

    explicit Toy(std::string toyName)
        : name {toyName}
    {
    }
};

void lookAt(const Toy& toy)
{
    std::cout << "  looking at the " << toy.name << '\n';
}

void lookIfThere(const Toy* toy)
{
    if (toy == nullptr)
    {
        std::cout << "  nothing to look at\n";
        return;
    }
    std::cout << "  looking at the " << toy->name << '\n';
}

void putInBox(std::unique_ptr<Toy> toy)
{
    std::cout << "  the box now owns the " << toy->name << '\n';
}

std::unique_ptr<Toy> buy(std::string name)
{
    return std::make_unique<Toy>(name);
}

int main()
{
    std::unique_ptr<Toy> feather {buy("feather")};
    std::cout << sizeof(feather) << ' ' << sizeof(Toy*) << '\n';

    lookAt(*feather);
    lookIfThere(feather.get());
    lookIfThere(nullptr);

    putInBox(std::move(feather));
    std::cout << "  back in main, feather is empty: " << (feather == nullptr) << '\n';
    // putInBox(feather);        does not compile: a unique_ptr cannot be copied
    return 0;
}
