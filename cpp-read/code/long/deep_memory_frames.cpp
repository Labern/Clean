// Build:  clang++ -std=c++20 deep_memory_frames.cpp -o deep_memory_frames
#include <iostream>   // std::cout: prints text to the terminal

int mealsEverServed {0};

void innerCall(int callNumber)
{
    int innerLocal {callNumber};
    std::cout << "  inner local, call " << callNumber << ": " << &innerLocal << '\n';
}

void outerCall()
{
    int outerLocal {1};
    std::cout << "  outer local:         " << &outerLocal << '\n';
    innerCall(1);
    innerCall(2);
}

int main()
{
    int mainLocal {0};
    int* onTheHeap {new int {7}};

    std::cout << "  static variable:     " << &mealsEverServed << '\n';
    std::cout << "  local in main:       " << &mainLocal << '\n';
    outerCall();
    std::cout << "  heap object:         " << onTheHeap << '\n';
    std::cout << "  the pointer itself:  " << &onTheHeap << '\n';

    delete onTheHeap;
    return 0;
}
