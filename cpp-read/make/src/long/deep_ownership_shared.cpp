// Build:  clang++ -std=c++20 deep_ownership_shared.cpp -o deep_ownership_shared
#include <iostream>   // std::cout: prints text to the terminal
#include <memory>     // std::shared_ptr, std::weak_ptr, std::make_shared: shared ownership
#include <string>     // std::string: text that owns its own memory

struct Kitten
{
    std::string name;
    std::shared_ptr<Kitten> strongFriend;   //#strong
    std::weak_ptr<Kitten> weakFriend;   //#weak

    explicit Kitten(std::string kittenName)
        : name {kittenName}
    {
    }

    ~Kitten()
    {
        std::cout << "  " << name << " destroyed\n";
    }
};

int main()
{
    std::cout << "two kittens that hold each other strongly\n";
    {
        std::shared_ptr<Kitten> misato {std::make_shared<Kitten>("Misato")};
        std::shared_ptr<Kitten> penPen {std::make_shared<Kitten>("Pen Pen")};
        misato->strongFriend = penPen;   //#cycle
        penPen->strongFriend = misato;   //#cycle
        std::cout << "  owners of Misato: " << misato.use_count() << '\n';   //#count
    }   //#leak
    std::cout << "the block closed, and nothing was destroyed\n";

    std::cout << "two cats that hold each other weakly\n";
    {
        std::shared_ptr<Kitten> ranni {std::make_shared<Kitten>("Ranni")};
        std::shared_ptr<Kitten> bigMan {std::make_shared<Kitten>("Big Man")};
        ranni->weakFriend = bigMan;   //#weaklink
        bigMan->weakFriend = ranni;   //#weaklink
        std::cout << "  owners of Ranni: " << ranni.use_count() << '\n';

        std::shared_ptr<Kitten> friendForNow {ranni->weakFriend.lock()};   //#lock
        if (friendForNow != nullptr)
        {
            std::cout << "  Ranni's friend is " << friendForNow->name << '\n';
        }
    }   //#freed
    std::cout << "the block closed\n";
    return 0;
}
