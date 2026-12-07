// Build:  g++ -std=c++20 -pthread deep_threads_queue.cpp -o deep_threads_queue
#include <condition_variable>   // std::condition_variable: lets a thread sleep until it is told to look again
#include <iostream>             // std::cout: prints text to the terminal
#include <mutex>                // std::mutex, std::unique_lock, std::lock_guard: one thread at a time
#include <queue>                // std::queue: first in, first out
#include <thread>               // std::thread: a second line of execution

std::queue<int> pendingOrders;
std::mutex queueLock;
std::condition_variable somethingChanged;   //#condition
bool noMoreOrders {false};

void matcher()   //#worker
{
    int matched {0};
    while (true)
    {
        std::unique_lock<std::mutex> hold {queueLock};   //#uniquelock
        somethingChanged.wait(hold, []()   //#wait
        {
            return pendingOrders.empty() == false || noMoreOrders;
        });
        if (pendingOrders.empty())   //#done
        {
            break;
        }
        int order {pendingOrders.front()};
        pendingOrders.pop();
        hold.unlock();   //#unlock
        matched = matched + order;
    }
    std::cout << "matched a total of " << matched << '\n';
}

int main()
{
    std::thread worker {matcher};

    for (int order {1}; order <= 5; ++order)
    {
        {
            std::lock_guard<std::mutex> hold {queueLock};   //#produce
            pendingOrders.push(order * 10);
        }
        somethingChanged.notify_one();   //#notify
    }

    {
        std::lock_guard<std::mutex> hold {queueLock};
        noMoreOrders = true;   //#finish
    }
    somethingChanged.notify_one();

    worker.join();
    return 0;
}
