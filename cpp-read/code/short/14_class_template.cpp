// Build:  clang++ -std=c++20 14_class_template.cpp -o 14_class_template
#include <iostream>   // std::cout: prints text to the terminal
#include <string>     // std::string: text that looks after its own memory

template <typename T, int capacity>
class LastFew
{
public:
    void add(const T& value)
    {
        values_[nextPosition_] = value;
        nextPosition_ = (nextPosition_ + 1) % capacity;
        if (count_ < capacity)
        {
            ++count_;
        }
    }

    int count() const
    {
        return count_;
    }

    const T& newest() const;

private:
    T values_ [capacity] {};
    int nextPosition_ {0};
    int count_ {0};
};

template <typename T, int capacity>
const T& LastFew<T, capacity>::newest() const
{
    int newestPosition {(nextPosition_ + capacity - 1) % capacity};
    return values_[newestPosition];
}

int main()
{
    LastFew<int, 3> recentLaps {};
    recentLaps.add(84012);
    recentLaps.add(83456);
    recentLaps.add(91250);
    recentLaps.add(82977);

    LastFew<std::string, 2> lastAtTheBowl {};
    lastAtTheBowl.add("Ranni");
    lastAtTheBowl.add("Big Man");
    lastAtTheBowl.add("Misato");

    std::cout << recentLaps.count() << " laps kept, newest " << recentLaps.newest() << "\n";
    std::cout << lastAtTheBowl.count() << " cats kept, newest " << lastAtTheBowl.newest() << "\n";
    std::cout << sizeof(recentLaps) << " and " << sizeof(lastAtTheBowl) << " bytes\n";
    return 0;
}
