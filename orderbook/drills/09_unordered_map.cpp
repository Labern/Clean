// DRILL 09: std::unordered_map
// A hash table: finds an order by its id in constant time on average, and keeps the keys in
// no particular order.
// Notice: find and contains only look. operator[] inserts an empty entry when the key is missing.
// Q: How many orders does the map hold just before the erase, and which line added the extra?

#include <cstdint>
#include <iostream>
#include <unordered_map>

using OrderId = std::uint64_t;

struct Order
{
    std::int64_t price = 0;
    std::uint32_t quantity = 0;
};

int main()
{
    std::unordered_map<OrderId, Order> orders;
    orders.emplace(7, Order{.price = 10'050, .quantity = 300});
    orders[9] = Order{.price = 10'100, .quantity = 200};

    // find hands back an iterator to the key and value, or end() when there is no such key.
    if (const auto found = orders.find(7); found != orders.end())
    {
        std::cout << "order " << found->first << ": " << found->second.quantity << '\n';
    }
    std::cout << std::boolalpha << "contains 8? " << orders.contains(8) << '\n';

    const std::uint32_t quantity = orders[8].quantity; // reads as a lookup, but inserts
    std::cout << "orders[8] has quantity " << quantity << "; size is now " << orders.size() << '\n';

    orders.erase(8);
    std::cout << "after erase: " << orders.size() << '\n';
}
