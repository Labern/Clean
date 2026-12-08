// Build:  clang++ -std=c++20 23_own_iterator.cpp -o 23_own_iterator
#include <iostream>   // std::cout: prints text to the terminal

class LapNumbers
{
public:
    class Position
    {
    public:
        explicit Position(int lap)
            : lap_ {lap}
        {
        }

        int
        operator*() const
        {
            return lap_;
        }

        Position&
        operator++()
        {
            ++lap_;
            return *this;
        }

        bool
        operator==(const Position& other) const = default;

    private:
        int lap_;
    };

    explicit LapNumbers(int lapsInRace)
        : lapsInRace_ {lapsInRace}
    {
    }

    Position begin() const
    {
        return Position {1};
    }

    Position end() const
    {
        return Position {lapsInRace_ + 1};
    }

private:
    int lapsInRace_;
};

int main()
{
    LapNumbers race {5};
    for (int lap : race)
    {
        std::cout << "lap " << lap << "\n";
    }

    LapNumbers::Position start {race.begin()};
    ++start;
    std::cout << "the position after begin holds " << *start << "\n";
    return 0;
}
