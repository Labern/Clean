// Build:  clang++ -std=c++20 deep_special_rules.cpp -o deep_special_rules
#include <iostream>      // std::cout: prints text to the terminal
#include <string>        // std::string: text that owns its own memory
#include <type_traits>   // std::is_copy_constructible_v, std::is_move_constructible_v: questions the compiler answers
#include <utility>       // std::move: marks an object as one whose insides may be taken

struct Plain
{
    std::string name;
};

struct CopyWritten
{
    std::string name;

    CopyWritten() = default;

    CopyWritten(const CopyWritten& other)
        : name {other.name}
    {
        std::cout << "  CopyWritten was copied\n";
    }
};

struct MoveOnly
{
    std::string name;

    MoveOnly() = default;
    MoveOnly(MoveOnly&& dying) = default;
};

int main()
{
    std::cout << "Plain        " << std::is_copy_constructible_v<Plain> << ' '
              << std::is_move_constructible_v<Plain> << '\n';
    std::cout << "CopyWritten  " << std::is_copy_constructible_v<CopyWritten> << ' '
              << std::is_move_constructible_v<CopyWritten> << '\n';
    std::cout << "MoveOnly     " << std::is_copy_constructible_v<MoveOnly> << ' '
              << std::is_move_constructible_v<MoveOnly> << '\n';

    CopyWritten first;
    first.name = "Misato";
    std::cout << "CopyWritten second {std::move(first)};\n";
    CopyWritten second {std::move(first)};
    std::cout << "  first still holds " << first.name << '\n';

    MoveOnly onlyOne;
    onlyOne.name = "Pen Pen";
    MoveOnly taken {std::move(onlyOne)};
    // MoveOnly copied {taken};      does not compile: declaring a move constructor deleted the copy

    std::cout << second.name << ' ' << taken.name << '\n';
    return 0;
}
