// Build:  clang++ -std=c++20 17_sole_owner.cpp -o 17_sole_owner
#include <iostream>   // std::cout: prints text to the terminal
#include <string>     // std::string: text that looks after its own memory
#include <utility>    // std::move: marks an object as one that may be emptied

struct Car
{
    std::string name;
};

template <typename T>
class SoleOwner
{
public:
    explicit SoleOwner(T* objectToOwn)
        : object_ {objectToOwn}
    {
    }

    ~SoleOwner()
    {
        delete object_;
    }

    SoleOwner(const SoleOwner& other) = delete;
    SoleOwner&
    operator=(const SoleOwner& other) = delete;

    SoleOwner(SoleOwner&& other) noexcept
        : object_ {other.object_}
    {
        other.object_ = nullptr;
    }

    SoleOwner&
    operator=(SoleOwner&& other) noexcept
    {
        if (this != &other)
        {
            delete object_;
            object_ = other.object_;
            other.object_ = nullptr;
        }
        return *this;
    }

    T*
    operator->() const
    {
        return object_;
    }

    T&
    operator*() const
    {
        return *object_;
    }

    explicit operator bool() const
    {
        return object_ != nullptr;
    }

private:
    T* object_;
};

int main()
{
    SoleOwner<Car> garageSpace {new Car {"Model S Performance"}};
    std::cout << garageSpace->name << "\n";

    SoleOwner<Car> newGarageSpace {std::move(garageSpace)};
    if (!garageSpace)
    {
        std::cout << "the first space is empty\n";
    }
    std::cout << (*newGarageSpace).name << " is in the new space\n";
    return 0;
}
