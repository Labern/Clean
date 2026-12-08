// Build:  clang++ -std=c++20 06_structs.cpp -o 06_structs
#include <cstdint>    // std::uint8_t: an unsigned whole number of exactly 8 bits
#include <iostream>   // std::cout: prints text to the terminal
#include <string>     // std::string: text that looks after its own memory

enum class Room : std::uint8_t
{
    Kitchen,
    LivingRoom,
    Bedroom
};

struct Cat
{
    std::string name;
    Room currentRoom;
    bool isKitten {false};
};

std::string nameOfRoom(Room room)
{
    switch (room)
    {
        case Room::Kitchen:
            return "kitchen";
        case Room::LivingRoom:
            return "living room";
        case Room::Bedroom:
            return "bedroom";
    }
    return "nowhere";
}

void moveCat(Cat& catToBeMoved, Room newRoom)
{
    catToBeMoved.currentRoom = newRoom;
}

int main()
{
    Cat ranni {"Ranni", Room::Bedroom};
    Cat penPen {"Pen Pen", Room::Kitchen, true};

    moveCat(penPen, Room::LivingRoom);

    std::cout << ranni.name << " is in the " << nameOfRoom(ranni.currentRoom) << "\n";
    std::cout << penPen.name << " is in the " << nameOfRoom(penPen.currentRoom) << "\n";
    std::cout << "LivingRoom is stored as " << static_cast<int>(Room::LivingRoom) << "\n";
    std::cout << "a Room takes " << sizeof(Room) << " byte\n";
    return 0;
}
