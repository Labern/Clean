// DRILL 07: std::vector
// A growable array in one block of memory: the container to reach for first.
// Notice: size is how many elements there are; capacity is how many fit before the block moves.
// Q: After reserve(4), which push_back has to move the elements?

#include <cstdint>
#include <iostream>
#include <vector>

struct Order
{
    std::uint64_t id = 0;
    std::uint32_t quantity = 0;
};

int main()
{
    std::vector<Order> orders;
    orders.reserve(4); // room for four; still empty

    for (std::uint64_t id = 1; id <= 5; ++id)
    {
        // Growing past the capacity moves every element to a bigger block, and any pointer,
        // reference or iterator into the old block is left dangling.
        orders.push_back({.id = id, .quantity = 100});
        std::cout << "size " << orders.size() << ", capacity " << orders.capacity() << '\n';
    }

    orders[0].quantity = 250; // not range-checked; orders.at(0) is

    std::uint64_t total = 0;
    for (const Order& order : orders)
    {
        total += order.quantity;
    }
    std::cout << "total quantity " << total << '\n';
}
