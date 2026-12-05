// DRILL 18: lambdas
// A function written where it is used, able to carry variables from the scope around it; the
// standard algorithms take one as their last argument.
// Notice: [limit] copies limit into the lambda when it is made. [&limit] refers to the original.
// Q: Why do the two counts differ when both lambdas have the same body?

#include <algorithm>
#include <cstdint>
#include <iostream>
#include <vector>

struct Order
{
    std::int64_t price = 0;
    std::uint32_t quantity = 0;
};

int main()
{
    std::vector<Order> bids{{9'950, 500}, {10'050, 200}, {10'000, 300}};

    // The comparison answers one question: does a belong before b?
    const auto dearer = [](const Order& a, const Order& b) { return a.price > b.price; };
    std::sort(bids.begin(), bids.end(), dearer);

    std::int64_t limit = 10'050;
    const auto by_value = [limit](const Order& order) { return order.price >= limit; };
    const auto by_reference = [&limit](const Order& order) { return order.price >= limit; };
    limit = 9'950;
    std::cout << "by value: " << std::count_if(bids.begin(), bids.end(), by_value) << '\n';
    std::cout << "by reference: " << std::count_if(bids.begin(), bids.end(), by_reference) << '\n';

    const auto large = std::find_if(bids.begin(), bids.end(),
                                    [](const Order& order) { return order.quantity >= 300; });
    if (large != bids.end())
    {
        std::cout << "best bid for 300 or more: " << large->price << '\n';
    }
}
