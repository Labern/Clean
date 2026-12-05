// DRILL 04: enum class
// A closed set of named values that never turns into an integer unless asked to.
// Notice: the switch has no default, so adding a value to Side makes the compiler point here.
// Q: What does the std::uint8_t after the colon change?

#include <cstdint>
#include <iostream>
#include <string_view>

enum class Side : std::uint8_t
{
    Buy,
    Sell,
};

[[nodiscard]] constexpr std::string_view to_text(Side side) noexcept
{
    switch (side)
    {
    case Side::Buy: return "buy";
    case Side::Sell: return "sell";
    }
    return "unknown"; // reached only if a stray number was cast to Side
}

int main()
{
    const Side side = Side::Sell;
    std::cout << to_text(side) << '\n';

    // int number = side;  does not compile: the conversion has to be asked for.
    std::cout << "stored as " << static_cast<int>(side) << " in " << sizeof(Side) << " byte\n";
}
