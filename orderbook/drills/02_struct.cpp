// DRILL 02: struct
// A struct is plain data with public members; use one when there is no rule of its own to protect.
// Notice: each member has a default value, and the order of the members alone changes the size.
// Q: Padded carries 11 bytes of padding and Packed only 3. Where are they?

#include <cstdint>
#include <iostream>

struct Padded
{
    std::uint8_t side = 0;
    std::uint64_t id = 0;
    std::uint32_t quantity = 0;
    std::int64_t price = 0;
};

// The same members, widest first. Each must start at a multiple of its own size.
struct Packed
{
    std::uint64_t id = 0;
    std::int64_t price = 0;
    std::uint32_t quantity = 0;
    std::uint8_t side = 0;
};

int main()
{
    Packed order{.id = 7, .price = 10'050, .quantity = 300};
    order.quantity -= 100;
    std::cout << "order " << order.id << ": " << order.quantity << " at " << order.price << '\n';

    std::cout << "Padded: " << sizeof(Padded) << " bytes, aligned to " << alignof(Padded) << '\n';
    std::cout << "Packed: " << sizeof(Packed) << " bytes, aligned to " << alignof(Packed) << '\n';
}
