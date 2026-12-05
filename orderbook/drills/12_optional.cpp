// DRILL 12: std::optional
// A value or nothing, with no special number standing in for "none": the best bid of an empty
// book is the classic case.
// Notice: an optional tests true when it holds a value. Only then may * be used to read it.
// Q: What does the value_or line print, and where does that number come from?

#include <cstdint>
#include <functional>
#include <iostream>
#include <map>
#include <optional>

using Price = std::int64_t;
using Bids = std::map<Price, std::uint32_t, std::greater<Price>>;

[[nodiscard]] std::optional<Price> best_bid(const Bids& bids)
{
    if (bids.empty())
    {
        return std::nullopt;
    }
    return bids.begin()->first;
}

int main()
{
    Bids bids;
    std::cout << std::boolalpha << "has a best bid? " << best_bid(bids).has_value() << '\n';
    std::cout << "or a fallback: " << best_bid(bids).value_or(0) << '\n';

    bids[10'000] = 500;
    bids[10'050] = 300;
    if (const std::optional<Price> best = best_bid(bids))
    {
        std::cout << "best bid " << *best << '\n';
    }
}
