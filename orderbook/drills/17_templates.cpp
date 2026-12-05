// DRILL 17: templates
// Code written once with a type left open; the compiler writes out a separate copy for each
// type it is used with.
// Notice: nothing states what Container must be. Whatever the body does with it is the demand.
// Q: How many versions of total does this program contain?

#include <cstdint>
#include <iostream>
#include <list>
#include <vector>

template <typename Container>
[[nodiscard]] std::uint64_t total(const Container& quantities)
{
    std::uint64_t sum = 0;
    for (const auto& quantity : quantities)
    {
        sum += quantity;
    }
    return sum;
}

template <typename T>
struct Range
{
    T low;
    T high;

    [[nodiscard]] bool contains(const T& value) const { return low <= value && value <= high; }
};

int main()
{
    const std::vector<std::uint32_t> resting{300, 200, 500};
    const std::list<std::uint64_t> traded{1'000, 2'500};
    std::cout << "resting " << total(resting) << ", traded " << total(traded) << '\n';

    const Range<std::int64_t> band{.low = 9'500, .high = 10'500};
    std::cout << std::boolalpha << "10050 inside the band? " << band.contains(10'050) << '\n';
}
