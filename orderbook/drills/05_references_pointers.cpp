// DRILL 05: references and pointers
// Three ways to give a function an object: a copy, a reference (another name for the caller's
// object), or a pointer (its address, which may be null).
// Notice: the two fill calls look alike in main; only the & in the signature tells them apart.
// Q: Which call leaves the caller's order unchanged, and what did it change instead?

#include <cstdint>
#include <iostream>

struct Order
{
    std::uint32_t remaining = 0;
};

void fill_copy(Order order, std::uint32_t traded) // by value: the function's own copy
{
    order.remaining -= traded;
}

void fill(Order& order, std::uint32_t traded) // by reference: the caller's order
{
    order.remaining -= traded;
}

[[nodiscard]] std::uint32_t remaining_of(const Order* order) // by pointer: may be null
{
    return order != nullptr ? order->remaining : 0;
}

int main()
{
    Order order{.remaining = 300};
    const Order& view = order; // a second name for the same order, and read-only

    fill_copy(order, 100);
    std::cout << "after fill_copy: " << view.remaining << '\n';
    fill(order, 100);
    std::cout << "after fill:      " << view.remaining << '\n';
    std::cout << "pointer: " << remaining_of(&order) << ", null: " << remaining_of(nullptr) << '\n';
}
