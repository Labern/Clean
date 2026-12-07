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

std::unique_ptr<Toy> buyToy(std::string name)   //#factory
{
    return std::make_unique<Toy>(name);
}

void play(const Toy& toyToPlayWith)   //#borrow
{
    std::cout << "  playing with the " << toyToPlayWith.name() << '\n';
}

int main()
{
    std::cout << "a block opens\n";
    {   //#scope
        Toy laserPointer {"laser pointer"};   //#scope
    }   //#scope
    std::cout << "the block closed\n";

    std::unique_ptr<Toy> misatoToy {std::make_unique<Toy>("feather")};   //#unique
    play(*misatoToy);   //#useborrow

    std::unique_ptr<Toy> penPenToy {std::move(misatoToy)};   //#move
    if (misatoToy == nullptr)   //#movedfrom
    {   //#movedfrom
        std::cout << "  Misato no longer has the feather\n";   //#movedfrom
    }   //#movedfrom

    Toy* justLooking {penPenToy.get()};   //#get
    std::cout << "  looking at the " << justLooking->name() << '\n';

    std::unique_ptr<Toy> ranniToy {buyToy("mouse")};   //#usefactory

    std::shared_ptr<Toy> sharedBall {std::make_shared<Toy>("ball")};   //#shared
    std::shared_ptr<Toy> bigManBall {sharedBall};   //#sharedcopy
    std::cout << "  owners of the ball: " << sharedBall.use_count() << '\n';   //#usecount

    std::weak_ptr<Toy> ballWatcher {sharedBall};   //#weak

    penPenToy.reset();   //#reset
    std::cout << "end of main\n";
    return 0;
}
