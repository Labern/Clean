// Build:  clang++ -std=c++20 -pthread 31_threads.cpp -o 31_threads
#include <atomic>     // std::atomic: a value several threads may change safely
#include <iostream>   // std::cout: prints text to the terminal
#include <mutex>      // std::mutex and std::lock_guard: one thread at a time
#include <thread>     // std::jthread: a thread that waits for itself when destroyed
#include <vector>     // std::vector: a row of values that can grow

int main()
{
    std::atomic<int> ordersCounted {0};
    std::vector<int> pricesSeen {};
    std::mutex pricesLock {};

    auto takeOrders = [&ordersCounted, &pricesSeen, &pricesLock](int firstPrice)
    {
        for (int order {0}; order < 1000; ++order)
        {
            ++ordersCounted;
            std::lock_guard<std::mutex> guard {pricesLock};
            pricesSeen.push_back(firstPrice + order);
        }
    };

    {
        std::jthread firstTaker {takeOrders, 15000};
        std::jthread secondTaker {takeOrders, 16000};
    }

    std::cout << ordersCounted.load() << " orders counted, ";
    std::cout << pricesSeen.size() << " prices stored\n";
    return 0;
}
