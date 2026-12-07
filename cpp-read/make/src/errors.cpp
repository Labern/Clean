// Build:  g++ -std=c++23 errors.cpp -o errors
#include <cassert>     // assert: stops the program if something that must be true is not
#include <expected>    // std::expected: a value, or the reason there is none
#include <iostream>    // std::cout: prints text to the terminal
#include <optional>    // std::optional: a value that may be absent
#include <stdexcept>   // std::runtime_error, std::out_of_range: ready-made exception types
#include <string>      // std::string: text that owns its own memory

static_assert(sizeof(int) == 4, "this program expects a 4-byte int");   //#staticassert

enum class OrderError
{
    BadQuantity,
    BadPrice
};

std::optional<int> gramsFor(const std::string& catName)   //#optional
{
    if (catName == "Misato")
    {
        return 125;
    }
    return std::nullopt;   //#nullopt
}

std::expected<int, OrderError> costInPence(int quantity, int priceInPence)   //#expected
{
    if (quantity <= 0)
    {
        return std::unexpected {OrderError::BadQuantity};   //#unexpected
    }
    return quantity * priceInPence;
}

int mealGrams(int mealNumber)
{
    if (mealNumber > 3)
    {
        throw std::out_of_range {"there are only three meals a day"};   //#throw
    }
    return 40;
}

[[nodiscard]] bool bowlIsEmpty(int grams) noexcept   //#nodiscard
{
    return grams == 0;
}

int main()
{
    std::optional<int> ranniGrams {gramsFor("Ranni")};
    if (!ranniGrams.has_value())   //#useoptional
    {
        std::cout << "no record for Ranni\n";
    }

    std::expected<int, OrderError> cost {costInPence(0, 15025)};
    if (!cost.has_value())   //#useexpected
    {
        std::cout << "order refused, reason number " << static_cast<int>(cost.error()) << '\n';   //#useexpected
    }

    try   //#try
    {   //#try
        int grams {mealGrams(4)};   //#try
        std::cout << grams << '\n';
    }   //#try
    catch (const std::out_of_range& problem)   //#catch
    {   //#catch
        std::cout << "caught: " << problem.what() << '\n';   //#catch
    }   //#catch

    int bowlGrams {50};
    assert(bowlGrams >= 0);   //#assert

    bool empty {bowlIsEmpty(bowlGrams)};   //#usenodiscard
    std::cout << empty << '\n';
    return 0;
}
