// Build:  clang++ -std=c++20 deep_templates_instances.cpp -o deep_templates_instances
#include <iostream>   // std::cout: prints text to the terminal
#include <string>     // std::string: text that owns its own memory

template<typename T>
class Counter
{
public:
    static int valuesRecorded;
    T lastValue {};

    void record(T value)
    {
        lastValue = value;
        valuesRecorded = valuesRecorded + 1;
    }
};

template<typename T>
int Counter<T>::valuesRecorded {0};

template<typename T>
T twice(T value)
{
    return value + value;
}

int main()
{
    Counter<int> lapCounter;
    Counter<int> pitCounter;
    Counter<std::string> nameCounter;

    lapCounter.record(91800);
    pitCounter.record(3);
    nameCounter.record("Misato");

    std::cout << Counter<int>::valuesRecorded << ' ' << Counter<std::string>::valuesRecorded << '\n';
    std::cout << sizeof(Counter<int>) << ' ' << sizeof(Counter<double>) << '\n';

    std::cout << twice(21) << ' ' << twice(1.5) << ' ' << twice(std::string {"Pen "}) << '\n';
    return 0;
}
