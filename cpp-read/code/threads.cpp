// Build:  clang++ -std=c++20 threads.cpp -o threads     (on Linux add -pthread; std::jthread needs a recent standard library)
#include <atomic>     // std::atomic: a value that several threads can change safely
#include <future>     // std::async, std::future: run a function elsewhere, collect its answer later
#include <iostream>   // std::cout: prints text to the terminal
#include <mutex>      // std::mutex, std::lock_guard: one thread at a time
#include <thread>     // std::thread, std::jthread: a second line of execution
#include <vector>     // std::vector: a growable array

std::mutex diaryLock;
std::vector<int> feedingDiary;

std::atomic<int> mealsServed {0};

void serveMeals(int howMany)
{
    for (int i {0}; i < howMany; ++i)
    {
        ++mealsServed;

        std::lock_guard<std::mutex> holdTheLock {diaryLock};
        feedingDiary.push_back(40);
    }
}

int slowestLap()
{
    return 93110;
}

int main()
{
    std::thread morningShift {serveMeals, 1000};
    std::thread eveningShift {serveMeals, 1000};
    morningShift.join();
    eveningShift.join();

    {
        std::jthread nightShift {serveMeals, 1000};
    }

    std::future<int> answerLater {std::async(std::launch::async, slowestLap)};
    int slowest {answerLater.get()};

    std::cout << mealsServed << " meals served, " << feedingDiary.size()
              << " diary lines, slowest lap " << slowest << '\n';
    return 0;
}
