// Build:  clang++ -std=c++20 16_laptime.cpp -o 16_laptime
#include <compare>    // std::strong_ordering: the type operator<=> returns here
#include <iostream>   // std::cout and std::ostream, the type of std::cout

class LapTime
{
public:
    explicit LapTime(int milliseconds)
        : milliseconds_ {milliseconds}
    {
    }

    LapTime&
    operator+=(const LapTime& other)
    {
        milliseconds_ = milliseconds_ + other.milliseconds_;
        return *this;
    }

    bool
    operator==(const LapTime& other) const = default;

    std::strong_ordering
    operator<=>(const LapTime& other) const = default;

    int milliseconds() const
    {
        return milliseconds_;
    }

private:
    int milliseconds_;
};

LapTime
operator+(LapTime left, const LapTime& right)
{
    left += right;
    return left;
}

std::ostream&
operator<<(std::ostream& output, const LapTime& lap)
{
    output << lap.milliseconds() << " ms";
    return output;
}

int main()
{
    LapTime firstLap {84012};
    LapTime secondLap {83456};

    LapTime bothLaps {firstLap + secondLap};
    LapTime sameAgain {operator+(firstLap, secondLap)};
    firstLap += secondLap;

    std::cout << bothLaps << "\n";
    std::cout << "long form gave the same: " << (sameAgain == bothLaps) << "\n";
    std::cout << "second lap differs from the total: " << (secondLap != bothLaps) << "\n";
    std::cout << "second lap is less than the total: " << (secondLap < bothLaps) << "\n";
    return 0;
}
