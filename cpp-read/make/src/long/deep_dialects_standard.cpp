// Build:  clang++ -std=c++20 deep_dialects_standard.cpp -o deep_dialects_standard
#include <iostream>   // std::cout: prints text to the terminal

int main()
{
    std::cout << __cplusplus << '\n';   //#macro

#if __cplusplus >= 202002L   //#test
    std::cout << "built as C++20 or later\n";
#else
    std::cout << "built as something older\n";
#endif
    return 0;
}
