// DRILL 14: std::expected
// A result, or the reason there is none, in one return value that the caller has to look at.
// Notice: it tests true on success; * reads the result and error() reads the reason.
// Q: Which check refuses sell(500, 900), and what does main read to find out?

#include <cstdint>
#include <expected>
#include <iostream>

enum class Error : std::uint8_t
{
    InvalidQuantity,
    InsufficientShares,
};

// Exceptions suit rare disasters. A refused order is routine, so the reason is returned.
[[nodiscard]] std::expected<int, Error> sell(int held, int quantity)
{
    if (quantity <= 0)
    {
        return std::unexpected{Error::InvalidQuantity};
    }
    if (quantity > held)
    {
        return std::unexpected{Error::InsufficientShares};
    }
    return held - quantity;
}

int main()
{
    if (const auto left = sell(500, 200))
    {
        std::cout << "sold 200, " << *left << " left\n";
    }
    const auto refused = sell(500, 900);
    const bool too_few = !refused && refused.error() == Error::InsufficientShares;
    std::cout << std::boolalpha << "selling 900 refused for too few shares? " << too_few << '\n';
}
