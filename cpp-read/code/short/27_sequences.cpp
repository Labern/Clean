// Build:  clang++ -std=c++20 27_sequences.cpp -o 27_sequences
#include <deque>        // std::deque: a row that grows at both ends
#include <functional>   // std::greater: a function object that compares with >
#include <iostream>     // std::cout: prints text to the terminal
#include <list>         // std::list: elements chained together, each in its own node
#include <queue>        // std::queue and std::priority_queue
#include <stack>        // std::stack: last in, first out
#include <string>       // std::string: text that looks after its own memory
#include <vector>       // std::vector: a row of values that can grow

int main()
{
    std::deque<int> recentLaps {83456, 82977};
    recentLaps.push_front(84012);
    recentLaps.push_back(91250);
    std::cout << recentLaps.front() << " at the front, " << recentLaps.back();
    std::cout << " at the back, " << recentLaps[1] << " by position\n";

    std::list<std::string> catsAtTheDoor {"Ranni", "Misato", "Big Man"};
    auto misato {catsAtTheDoor.begin()};
    ++misato;
    auto bigMan {misato};
    ++bigMan;
    catsAtTheDoor.erase(misato);
    std::cout << "still valid after its neighbour was erased: " << *bigMan << "\n";

    std::queue<int> ordersAtThisPrice {};
    ordersAtThisPrice.push(1001);
    ordersAtThisPrice.push(1002);
    ordersAtThisPrice.push(1003);
    std::cout << "first in, first out: " << ordersAtThisPrice.front();
    ordersAtThisPrice.pop();
    std::cout << ", then " << ordersAtThisPrice.front() << "\n";

    std::stack<std::string> undoList {};
    undoList.push("add order 1001");
    undoList.push("cancel order 1001");
    std::cout << "last in, first out: " << undoList.top() << "\n";

    std::priority_queue<int> bids {};
    bids.push(14990);
    bids.push(15100);
    bids.push(15025);
    std::cout << "highest bid: " << bids.top();
    bids.pop();
    std::cout << ", then " << bids.top() << "\n";

    std::priority_queue<int, std::vector<int>, std::greater<int>> asks {};
    asks.push(15200);
    asks.push(15150);
    asks.push(15300);
    std::cout << "lowest ask: " << asks.top() << "\n";
    return 0;
}
