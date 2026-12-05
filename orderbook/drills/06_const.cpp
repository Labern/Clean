// DRILL 06: const
// A promise not to change something, which the compiler holds you to; use it wherever it fits.
// Notice: const after a member function's parameter list is a promise about the object itself.
// Q: Which line in main would stop compiling if volume() lost its const?

#include <cstdint>
#include <iostream>

// constexpr goes further than const: the value is known while compiling.
constexpr std::int64_t tick_size = 5;

class PriceLevel
{
public:
    void add(std::uint32_t quantity) noexcept { volume_ += quantity; }
    [[nodiscard]] std::uint64_t volume() const noexcept { return volume_; }

private:
    std::uint64_t volume_ = 0;
};

[[nodiscard]] constexpr bool on_tick(std::int64_t price) noexcept
{
    return price % tick_size == 0;
}

int main()
{
    const std::int64_t price = 10'050; // set once, never assigned again
    static_assert(on_tick(price));     // worked out by the compiler, not at run time

    PriceLevel level;
    level.add(300);
    const PriceLevel& view = level; // the same object, read-only through this name
    // view.add(100);  does not compile: add is not a const member function.
    std::cout << "volume " << view.volume() << '\n';
    std::cout << std::boolalpha << price << " on tick? " << on_tick(price) << '\n';
}
