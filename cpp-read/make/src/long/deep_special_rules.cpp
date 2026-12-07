// Build:  clang++ -std=c++20 deep_special_rules.cpp -o deep_special_rules
#include <iostream>      // std::cout: prints text to the terminal
#include <string>        // std::string: text that owns its own memory
#include <type_traits>   // std::is_copy_constructible_v, std::is_move_constructible_v: questions the compiler answers
#include <utility>       // std::move: marks an object as one whose insides may be taken

struct Plain   //#plain
{
    std::string name;
};

struct CopyWritten   //#copywritten
{
    std::string name;

    CopyWritten() = default;   //#bringback

    CopyWritten(const CopyWritten& other)
        : name {other.name}
    {
        std::cout << "  CopyWritten was copied\n";
    }
};

struct MoveOnly   //#moveonly
{
    std::string name;

    MoveOnly() = default;
    MoveOnly(MoveOnly&& dying) = default;
};

int main()
{
    std::cout << "Plain        " << std::is_copy_constructible_v<Plain> << ' '
              << std::is_move_constructible_v<Plain> << '\n';   //#askplain
    std::cout << "CopyWritten  " << std::is_copy_constructible_v<CopyWritten> << ' '
              << std::is_move_constructible_v<CopyWritten> << '\n';   //#askcopy
    std::cout << "MoveOnly     " << std::is_copy_constructible_v<MoveOnly> << ' '
              << std::is_move_constructible_v<MoveOnly> << '\n';   //#askmove

    CopyWritten first;
    first.name = "Misato";
    std::cout << "CopyWritten second {std::move(first)};\n";
    CopyWritten second {std::move(first)};   //#fallback
    std::cout << "  first still holds " << first.name << '\n';   //#stillthere

    MoveOnly onlyOne;
    onlyOne.name = "Pen Pen";
    MoveOnly taken {std::move(onlyOne)};   //#realmove
    // MoveOnly copied {taken};      does not compile: declaring a move constructor deleted the copy   //#nocopy

    std::cout << second.name << ' ' << taken.name << '\n';
    return 0;
}
