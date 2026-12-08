// Build:  clang++ -std=c++20 30_bits.cpp -o 30_bits
#include <cstdint>    // std::uint8_t, std::uint32_t, std::int64_t: whole numbers of an exact size
#include <iostream>   // std::cout: prints text to the terminal

constexpr std::uint8_t frontLeftDoor {0b00000001};
constexpr std::uint8_t frontRightDoor {0b00000010};
constexpr std::uint8_t rearLeftDoor {0b00000100};
constexpr std::uint8_t rearRightDoor {0b00001000};

struct LooselyPacked
{
    std::uint8_t gear;
    std::int64_t odometer;
    std::uint8_t doors;
};

struct TightlyPacked
{
    std::int64_t odometer;
    std::uint8_t gear;
    std::uint8_t doors;
};

int main()
{
    std::uint8_t openDoors {0};

    openDoors |= frontLeftDoor;
    openDoors |= rearRightDoor;
    std::cout << "two doors open, as a number: " << static_cast<int>(openDoors) << "\n";

    bool rearRightIsOpen {(openDoors & rearRightDoor) != 0};
    bool rearLeftIsOpen {(openDoors & rearLeftDoor) != 0};
    std::cout << "rear right open: " << rearRightIsOpen << ", rear left open: " << rearLeftIsOpen << "\n";

    openDoors &= ~frontLeftDoor;
    openDoors ^= frontRightDoor;
    std::cout << "after closing one and flipping another: " << static_cast<int>(openDoors) << "\n";

    std::cout << "1 << 3 is " << (1 << 3) << ", and 0x0F is " << 0x0F << "\n";

    std::uint32_t colour {0x33AAFF};
    std::uint32_t red {(colour >> 16) & 0xFF};
    std::uint32_t green {(colour >> 8) & 0xFF};
    std::uint32_t blue {colour & 0xFF};
    std::cout << "red " << red << ", green " << green << ", blue " << blue << "\n";

    std::cout << "loosely packed: " << sizeof(LooselyPacked) << " bytes, tightly packed: ";
    std::cout << sizeof(TightlyPacked) << " bytes\n";
    return 0;
}
