// Build:  clang++ -std=c++20 deep_functions_callbacks.cpp -o deep_functions_callbacks
#include <functional>   // std::function: a box for anything callable with a given shape
#include <iostream>     // std::cout: prints text to the terminal
#include <vector>       // std::vector: a growable array

void announceLap(int milliseconds)
{
    std::cout << "  lap: " << milliseconds << " ms\n";
}

void runWithPointer(void (*onLap)(int))   //#pointer
{
    onLap(91800);
}

template<typename Callable>
void runWithTemplate(Callable onLap)   //#template
{
    onLap(92400);
}

class LapTimer
{
private:
    std::vector<std::function<void(int)>> listeners_;   //#list

public:
    void onLapFinished(std::function<void(int)> listener)   //#subscribe
    {
        listeners_.push_back(listener);
    }

    void finishLap(int milliseconds)   //#fire
    {
        for (const std::function<void(int)>& listener : listeners_)
        {
            listener(milliseconds);
        }
    }
};

int main()
{
    int bestSoFar {99999};

    runWithPointer(announceLap);   //#usepointer
    runWithTemplate([&bestSoFar](int milliseconds)   //#usetemplate
    {
        if (milliseconds < bestSoFar)
        {
            bestSoFar = milliseconds;
        }
    });

    LapTimer timer;
    timer.onLapFinished(announceLap);   //#addfunction
    timer.onLapFinished([&bestSoFar](int milliseconds)   //#addlambda
    {
        if (milliseconds < bestSoFar)
        {
            bestSoFar = milliseconds;
        }
    });

    timer.finishLap(91200);
    timer.finishLap(93000);
    std::cout << "  best so far: " << bestSoFar << '\n';
    return 0;
}
