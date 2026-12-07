// Build:  clang++ -std=c++20 08_ownership.cpp -o 08_ownership
#include <iostream>   // std::cout: prints text to the terminal
#include <memory>     // std::unique_ptr, std::shared_ptr, std::weak_ptr, std::make_unique, std::make_shared
#include <string>     // std::string: text that owns its own memory
#include <utility>    // std::move: marks an object as one whose insides may be taken

class Toy
{
private:
    std::string name_;

public:
    explicit Toy(std::string name)
        : name_ {name}
    {
        std::cout << "  " << name_ << " made\n";
    }

    ~Toy()
    {
        std::cout << "  " << name_ << " destroyed\n";
    }

    const std::string& name() const
    {
        return name_;
    }
};

std::unique_ptr<Toy> buyToy(std::string name)
{
    return std::make_unique<Toy>(name);
}

void play(const Toy& toyToPlayWith)
{
    std::cout << "  playing with the " << toyToPlayWith.name() << '\n';
}

int main()
{
    std::cout << "a block opens\n";
    {
        Toy laserPointer {"laser pointer"};
    }
    std::cout << "the block closed\n";

    std::unique_ptr<Toy> misatoToy {std::make_unique<Toy>("feather")};
    play(*misatoToy);

    std::unique_ptr<Toy> penPenToy {std::move(misatoToy)};
    if (misatoToy == nullptr)
    {
        std::cout << "  Misato no longer has the feather\n";
    }

    Toy* justLooking {penPenToy.get()};
    std::cout << "  looking at the " << justLooking->name() << '\n';

    std::unique_ptr<Toy> ranniToy {buyToy("mouse")};

    std::shared_ptr<Toy> sharedBall {std::make_shared<Toy>("ball")};
    std::shared_ptr<Toy> bigManBall {sharedBall};
    std::cout << "  owners of the ball: " << sharedBall.use_count() << '\n';

    std::weak_ptr<Toy> ballWatcher {sharedBall};

    penPenToy.reset();
    std::cout << "end of main\n";
    return 0;
}
