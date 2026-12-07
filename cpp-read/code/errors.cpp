// Build:  clang++ -std=c++23 errors.cpp -o errors     (std::expected needs C++23)
#include <cassert>     // assert: stops the program if something that must be true is not
#include <expected>    // std::expected: a value, or the reason there is none
#include <iostream>    // std::cout: prints text to the terminal
#include <optional>    // std::optional: a value that may be absent
#include <stdexcept>   // std::runtime_error, std::out_of_range: ready-made exception types
#include <string>      // std::string: text that owns its own memory

static_assert(sizeof(int) == 4, "this program expects a 4-byte int");

enum class OrderError
{
    BadQuantity,
    BadPrice
};

std::optional<int> gramsFor(const std::string& catName)
{
    if (catName == "Misato")
    {
        return 125;
    }
    return std::nullopt;
}

std::expected<int, OrderError> costInPence(int quantity, int priceInPence)
{
    if (quantity <= 0)
    {
        return std::unexpected {OrderError::BadQuantity};
    }
    return quantity * priceInPence;
}

int mealGrams(int mealNumber)
{
    if (mealNumber > 3)
    {
        throw std::out_of_range {"there are only three meals a day"};
    }
    return 40;
}

[[nodiscard]] bool bowlIsEmpty(int grams) noexcept
{
    return grams == 0;
}

int main()
{
    std::optional<int> ranniGrams {gramsFor("Ranni")};
    if (!ranniGrams.has_value())
    {
        std::cout << "no record for Ranni\n";
    }

    std::expected<int, OrderError> cost {costInPence(0, 15025)};
    if (!cost.has_value())
    {
        std::cout << "order refused, reason number " << static_cast<int>(cost.error()) << '\n';
    }

    try
    {
        int grams {mealGrams(4)};
        std::cout << grams << '\n';
    }
    catch (const std::out_of_range& problem)
    {
        std::cout << "caught: " << problem.what() << '\n';
    }

    int bowlGrams {50};
    assert(bowlGrams >= 0);

    bool empty {bowlIsEmpty(bowlGrams)};
    std::cout << empty << '\n';
    return 0;
}
