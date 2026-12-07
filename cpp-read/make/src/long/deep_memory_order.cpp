// Build:  clang++ -std=c++20 deep_memory_order.cpp -o deep_memory_order
#include <iostream>   // std::cout: prints text to the terminal
#include <string>     // std::string: text that owns its own memory

struct Announcer
{
    std::string label;

    explicit Announcer(std::string text)
        : label {text}
    {
        std::cout << "  + " << label << '\n';
    }

    ~Announcer()
    {
        std::cout << "  - " << label << '\n';
    }
};

Announcer wholeProgram {"static: made before main"};   //#static

void feed()
{
    Announcer bowl {"stack: bowl inside feed"};   //#local
    Announcer spoon {"stack: spoon inside feed"};   //#local
}   //#localend

int main()
{
    std::cout << "main starts\n";
    Announcer first {"stack: first in main"};   //#main

    {
        Announcer inner {"stack: inside a block"};   //#block
    }   //#block

    feed();   //#call

    Announcer* onTheHeap {new Announcer {"heap: made by new"}};   //#heap
    Announcer {"temporary: no name"};   //#temporary

    Announcer trio [3] {Announcer {"array: 0"}, Announcer {"array: 1"}, Announcer {"array: 2"}};   //#array

    delete onTheHeap;   //#delete
    std::cout << "main ends\n";
    return 0;
}
