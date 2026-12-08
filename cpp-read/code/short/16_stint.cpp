// Build:  clang++ -std=c++20 16_stint.cpp -o 16_stint
#include <cstddef>    // std::size_t: the whole-number type used for sizes and positions
#include <iostream>   // std::cout: prints text to the terminal
#include <vector>     // std::vector: a row of values that can grow

class Stint
{
public:
    void add(int lapTime)
    {
        lapTimes_.push_back(lapTime);
    }

    int&
    operator[](std::size_t position)
    {
        return lapTimes_[position];
    }

    const int&
    operator[](std::size_t position) const
    {
        return lapTimes_[position];
    }

    explicit operator bool() const
    {
        return !lapTimes_.empty();
    }

private:
    std::vector<int> lapTimes_;
};

class FasterThan
{
public:
    explicit FasterThan(int limit)
        : limit_ {limit}
    {
    }

    bool
    operator()(int lapTime) const
    {
        return lapTime < limit_;
    }

private:
    int limit_;
};

class LapCounter
{
public:
    LapCounter&
    operator++()
    {
        ++laps_;
        return *this;
    }

    int laps() const
    {
        return laps_;
    }

private:
    int laps_ {0};
};

int main()
{
    Stint firstStint {};
    if (!firstStint)
    {
        std::cout << "the stint is empty\n";
    }

    firstStint.add(84012);
    firstStint.add(83456);
    firstStint[0] = 83999;

    const Stint& readOnlyStint {firstStint};
    std::cout << "first lap " << readOnlyStint[0] << "\n";

    FasterThan underEightyFourSeconds {84000};
    LapCounter quickLaps {};
    for (std::size_t position {0}; position < 2; ++position)
    {
        if (underEightyFourSeconds(firstStint[position]))
        {
            ++quickLaps;
        }
    }
    std::cout << quickLaps.laps() << " laps under 84 seconds\n";
    return 0;
}
