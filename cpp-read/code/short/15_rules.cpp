// Build:  clang++ -std=c++20 15_rules.cpp -o 15_rules
#include <iostream>      // std::cout: prints text to the terminal
#include <string>        // std::string: text that looks after its own memory
#include <type_traits>   // std::is_copy_constructible_v and its relatives: facts about a type
#include <utility>       // std::move: marks an object as one that may be emptied
#include <vector>        // std::vector: a row of values that can grow

struct SessionNotes
{
    std::string driver;
    std::vector<int> lapTimes;
};

class SensorLink
{
public:
    SensorLink() = default;
    SensorLink(const SensorLink& other) = delete;
    SensorLink&
    operator=(const SensorLink& other) = delete;
};

class Counted
{
public:
    Counted() = default;

    Counted(const Counted& other)
        : value_ {other.value_}
    {
        std::cout << "  the copy constructor ran\n";
    }

    ~Counted()
    {
    }

private:
    int value_ {0};
};

static_assert(std::is_copy_constructible_v<SessionNotes>);
static_assert(std::is_move_constructible_v<SessionNotes>);
static_assert(!std::is_copy_constructible_v<SensorLink>);
static_assert(!std::is_copy_assignable_v<SensorLink>);
static_assert(!std::is_move_constructible_v<SensorLink>);

int main()
{
    SessionNotes friday {"Londaro", {84012, 83456}};
    SessionNotes copyOfFriday {friday};
    SessionNotes movedFriday {std::move(friday)};
    std::cout << copyOfFriday.lapTimes.size() << " laps in the copy, ";
    std::cout << movedFriday.lapTimes.size() << " laps in the moved one\n";

    Counted first {};
    std::cout << "Counted second {std::move(first)};\n";
    Counted second {std::move(first)};
    return 0;
}
