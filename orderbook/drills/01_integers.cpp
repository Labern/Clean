// DRILL 01: fixed-width integers
// <cstdint> names integers by their exact size; an exchange uses them for every price and quantity.
// Notice: money is whole pence in a signed 64-bit integer, never a double.
// Q: Would `cost` still be right if it were a std::uint32_t?

#include <cstdint>
#include <iostream>
#include <limits>

int main()
{
    const std::int64_t price = 12'345'678; // pence; the ' only groups the digits
    const std::uint32_t quantity = 400;
    const std::int64_t cost = price * quantity;
    std::cout << "cost in pence:    " << cost << '\n';
    std::cout << "largest uint32_t: " << std::numeric_limits<std::uint32_t>::max() << '\n';

    // A double cannot hold a tenth exactly, so sums of pounds and pence drift.
    const double sum = 0.1 + 0.2;
    std::cout << std::boolalpha << "0.1 + 0.2 == 0.3?   " << (sum == 0.3) << '\n';
    std::cout << "10 + 20 == 30 pence? " << (10 + 20 == 30) << '\n';

    // Unsigned arithmetic wraps round instead of going negative.
    std::uint32_t remaining = 100;
    remaining -= 101;
    std::cout << "100 - 101, unsigned: " << remaining << '\n';
}
