// DRILL 03: class
// A class keeps its data private so that only its own functions can change it; use one when
// there is a rule that must hold at all times.
// Notice: reserve refuses rather than break the rule, and [[nodiscard]] makes the caller look.
// Q: Why can no code outside Balance make available_ or reserved_ negative?

#include <cstdint>
#include <iostream>

class Balance
{
public:
    explicit Balance(std::int64_t opening)
        : available_(opening > 0 ? opening : 0)
    {
    }

    [[nodiscard]] bool reserve(std::int64_t amount) noexcept
    {
        if (amount < 0 || amount > available_)
        {
            return false;
        }
        available_ -= amount;
        reserved_ += amount;
        return true;
    }

    [[nodiscard]] std::int64_t available() const noexcept { return available_; }
    [[nodiscard]] std::int64_t reserved() const noexcept { return reserved_; }

private:
    std::int64_t available_ = 0;
    std::int64_t reserved_ = 0;
};

int main()
{
    Balance cash{50'000};
    std::cout << std::boolalpha << "reserve 30000: " << cash.reserve(30'000) << '\n';
    std::cout << "and again:     " << cash.reserve(30'000) << '\n';
    std::cout << "available " << cash.available() << ", reserved " << cash.reserved() << '\n';
}
