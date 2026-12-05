// DRILL 13: std::variant
// One object that holds exactly one of a fixed list of types: here, the events an exchange emits.
// Notice: `const auto&` makes the lambda a template, so it is compiled once for each type inside.
// Q: Which print runs for each std::visit call, and what decides it?

#include <cstdint>
#include <iostream>
#include <variant>

struct Accepted
{
    std::uint64_t order_id = 0;
};

struct Traded
{
    std::uint32_t quantity = 0;
};

void print(const Accepted& event)
{
    std::cout << "accepted order " << event.order_id << '\n';
}

void print(const Traded& event)
{
    std::cout << "traded " << event.quantity << '\n';
}

int main()
{
    std::variant<Accepted, Traded> event = Accepted{.order_id = 7};
    std::visit([](const auto& held) { print(held); }, event);
    event = Traded{.quantity = 300}; // the same variable now holds the other type
    std::visit([](const auto& held) { print(held); }, event);

    const Traded* trade = std::get_if<Traded>(&event); // null unless a Traded is inside
    std::cout << "quantity through get_if: " << (trade != nullptr ? trade->quantity : 0) << '\n';
}
