// Build:  clang++ -std=c++20 10_memory.cpp -o 10_memory
#include <iostream>   // std::cout: prints text to the terminal

class LapRecorder
{
public:
    explicit LapRecorder(int mostLaps)
        : lapTimes_ {new int [mostLaps]}
        , mostLaps_ {mostLaps}
    {
        std::cout << "recorder made, room for " << mostLaps_ << " laps\n";
    }

    ~LapRecorder()
    {
        delete [] lapTimes_;
        std::cout << "recorder with room for " << mostLaps_ << " laps destroyed\n";
    }

    LapRecorder(const LapRecorder& other) = delete;
    LapRecorder&
    operator=(const LapRecorder& other) = delete;

    void record(int lapTime)
    {
        if (lapsRecorded_ < mostLaps_)
        {
            lapTimes_[lapsRecorded_] = lapTime;
            ++lapsRecorded_;
        }
    }

private:
    int* lapTimes_;
    int mostLaps_;
    int lapsRecorded_ {0};
};

int main()
{
    LapRecorder practice {3};
    {
        LapRecorder qualifying {12};
        qualifying.record(83456);
    }
    std::cout << "after the inner braces\n";

    LapRecorder* race {new LapRecorder {50}};
    race->record(84012);
    delete race;
    std::cout << "end of main\n";
    return 0;
}
