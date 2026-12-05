// DRILL 10: std::list
// A doubly linked list: every element sits in its own node, so one can leave the middle
// without disturbing the rest.
// Notice: insert returns an iterator, a handle on that one element, which is kept for later.
// Q: Why is `third` still safe to use after `second` has been erased?

#include <cstdint>
#include <iostream>
#include <list>

using OrderId = std::uint64_t;

int main()
{
    std::list<OrderId> queue; // orders waiting at one price, oldest at the front
    queue.push_back(11);
    const auto second = queue.insert(queue.end(), 12);
    const auto third = queue.insert(queue.end(), 13);
    queue.push_back(14);

    // Erasing unlinks one node in constant time and moves nothing, so every other iterator
    // stays good. A vector would shift 13 and 14 down, and iterators to them would dangle.
    queue.erase(second);
    std::cout << "third still refers to " << *third << '\n';
    queue.erase(third);

    for (const OrderId id : queue)
    {
        std::cout << id << ' ';
    }
    std::cout << '\n';
}
