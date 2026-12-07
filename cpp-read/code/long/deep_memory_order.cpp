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

Announcer wholeProgram {"static: made before main"};

void feed()
{
    Announcer bowl {"stack: bowl inside feed"};
    Announcer spoon {"stack: spoon inside feed"};
}

int main()
{
    std::cout << "main starts\n";
    Announcer first {"stack: first in main"};

    {
        Announcer inner {"stack: inside a block"};
    }

    feed();

    Announcer* onTheHeap {new Announcer {"heap: made by new"}};
    Announcer {"temporary: no name"};

    Announcer trio [3] {Announcer {"array: 0"}, Announcer {"array: 1"}, Announcer {"array: 2"}};

    delete onTheHeap;
    std::cout << "main ends\n";
    return 0;
}
