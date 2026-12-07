// Build:  clang++ -std=c++20 deep_classes_const.cpp -o deep_classes_const
#include <iostream>   // std::cout: prints text to the terminal

class LapLog
{
private:
    int laps_ [3] {91800, 92400, 91200};
    mutable int timesRead_ {0};

public:
    int& at(int index)
    {
        std::cout << "  at(), the version that may change the log\n";
        return laps_[index];
    }

    const int& at(int index) const
    {
        std::cout << "  at() const, the read-only version\n";
        timesRead_ = timesRead_ + 1;
        return laps_[index];
    }

    int timesRead() const
    {
        return timesRead_;
    }
};

void printFirstLap(const LapLog& logToRead)
{
    std::cout << logToRead.at(0) << '\n';
}

int main()
{
    LapLog log;
    const LapLog frozenLog {};

    log.at(0) = 90900;
    printFirstLap(log);
    std::cout << frozenLog.at(1) << '\n';
    // frozenLog.at(1) = 1;      does not compile: the const version returns a const int&

    std::cout << log.timesRead() << ' ' << frozenLog.timesRead() << '\n';
    return 0;
}
