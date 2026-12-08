// Build:  clang++ -std=c++20 13_errors.cpp -o 13_errors
#include <iostream>    // std::cout: prints text to the terminal
#include <optional>    // std::optional: holds a value or nothing
#include <stdexcept>   // std::runtime_error: an exception that carries a message
#include <string>      // std::string: text that looks after its own memory
#include <vector>      // std::vector: a row of values that can grow

class ScopeNote
{
public:
    explicit ScopeNote(std::string place)
        : place_ {place}
    {
        std::cout << "entered " << place_ << "\n";
    }

    ~ScopeNote()
    {
        std::cout << "left " << place_ << "\n";
    }

private:
    std::string place_;
};

int priceInPence(int pounds, int pence)
{
    if (pence < 0 || pence > 99)
    {
        throw std::runtime_error {"pence must be between 0 and 99"};
    }
    return pounds * 100 + pence;
}

std::optional<int> bestBid(const std::vector<int>& bidsInPence)
{
    if (bidsInPence.empty())
    {
        return std::nullopt;
    }
    int highest {bidsInPence[0]};
    for (int bid : bidsInPence)
    {
        if (bid > highest)
        {
            highest = bid;
        }
    }
    return highest;
}

int penceOnly(int priceInPence) noexcept
{
    return priceInPence % 100;
}

int main()
{
    try
    {
        ScopeNote note {"order entry"};
        int goodPrice {priceInPence(150, 25)};
        std::cout << goodPrice << " pence, of which " << penceOnly(goodPrice) << "\n";
        int badPrice {priceInPence(150, 250)};
        std::cout << "this line never runs: " << badPrice << "\n";
    }
    catch (const std::runtime_error& problem)
    {
        std::cout << "refused: " << problem.what() << "\n";
    }

    std::vector<int> noBids {};
    std::optional<int> best {bestBid(noBids)};
    if (!best.has_value())
    {
        std::cout << "no bids yet\n";
    }
    best = bestBid({15025, 14990});
    std::cout << "best bid " << best.value() << "\n";
    return 0;
}
