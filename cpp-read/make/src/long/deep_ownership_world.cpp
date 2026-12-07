// Build:  clang++ -std=c++20 deep_ownership_world.cpp -o deep_ownership_world
#include <cstddef>    // std::size_t: the type of sizes and counts
#include <iostream>   // std::cout: prints text to the terminal
#include <memory>     // std::unique_ptr and std::make_unique: one owner for a heap object
#include <string>     // std::string: text that owns its own memory
#include <vector>     // std::vector: a growable array

struct Actor
{
    std::string name;

    explicit Actor(std::string actorName)
        : name {actorName}
    {
    }

    ~Actor()
    {
        std::cout << "  " << name << " destroyed\n";
    }
};

class World
{
private:
    std::vector<std::unique_ptr<Actor>> actors_;   //#owns

public:
    Actor* spawn(std::string name)   //#spawn
    {
        actors_.push_back(std::make_unique<Actor>(name));
        return actors_.back().get();   //#observer
    }

    void destroy(const Actor* actorToRemove)   //#destroy
    {
        for (std::size_t index {0}; index < actors_.size(); ++index)
        {
            if (actors_[index].get() == actorToRemove)
            {
                actors_.erase(actors_.begin() + index);   //#erase
                return;
            }
        }
    }

    std::size_t actorCount() const
    {
        return actors_.size();
    }
};

int main()
{
    World level;
    Actor* mirror {level.spawn("mirror")};   //#use
    Actor* lamp {level.spawn("lamp")};
    level.spawn("door");

    std::cout << mirror->name << ' ' << lamp->name << ' ' << level.actorCount() << '\n';   //#stillgood

    std::cout << "level.destroy(lamp);\n";
    level.destroy(lamp);   //#usedestroy
    lamp = nullptr;   //#clear

    std::cout << level.actorCount() << " actors left\n";
    std::cout << "the closing brace of main\n";
    return 0;
}
