// Build:  g++ -std=c++20 -pthread deep_threads_race.cpp -o deep_threads_race
#include <atomic>     // std::atomic: a value that several threads may change safely
#include <iostream>   // std::cout: prints text to the terminal
#include <mutex>      // std::mutex and std::lock_guard: one thread at a time
#include <thread>     // std::thread: a second line of execution

std::atomic<int> atomicLaps {0};
int guardedLaps {0};
std::mutex lapsLock;

void countWithAtomic()
{
    for (int lap {0}; lap < 100000; ++lap)
    {
        ++atomicLaps;
    }
}

void countWithLock()
{
    for (int lap {0}; lap < 100000; ++lap)
    {
        std::lock_guard<std::mutex> hold {lapsLock};
        guardedLaps = guardedLaps + 1;
    }
}

int main()
{
    std::thread first {countWithAtomic};
    std::thread second {countWithAtomic};
    first.join();
    second.join();

    std::thread third {countWithLock};
    std::thread fourth {countWithLock};
    third.join();
    fourth.join();

    std::cout << atomicLaps << ' ' << guardedLaps << '\n';
    return 0;
}
