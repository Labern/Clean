// Build:  clang++ -std=c++20 machine.cpp -o machine
#include <cstdint>    // std::uint8_t, std::uint32_t, std::uint64_t: whole numbers of an exact size
#include <iostream>   // std::cout: prints text to the terminal

struct OrderWasteful
{
    std::uint8_t side;
    std::uint64_t orderId;
    std::uint8_t type;
    std::uint32_t quantity;
};

struct OrderPacked
{
    std::uint64_t orderId;
    std::uint32_t quantity;
    std::uint8_t side;
    std::uint8_t type;
};

constexpr std::uint8_t flagHasEaten {0b0000'0001};   //#flagdef
constexpr std::uint8_t flagIsAsleep {0b0000'0010};   //#flagdef
constexpr std::uint8_t flagIsIndoors {0b0000'0100};   //#flagdef

struct DoorSensor
{
    std::uint8_t isOpen : 1;   //#bitfield
    std::uint8_t isLocked : 1;   //#bitfield
    std::uint8_t batteryLevel : 4;   //#bitfield
};

union NumberOrBytes   //#union
{   //#union
    std::uint32_t number;   //#union
    std::uint8_t bytes[4];   //#union
};   //#union

struct alignas(64) LapCounter   //#alignas
{
    std::uint64_t laps {0};
};

int main()
{
    std::cout << "wasteful order: " << sizeof(OrderWasteful) << " bytes\n";   //#sizeof
    std::cout << "packed order:   " << sizeof(OrderPacked) << " bytes\n";
    std::cout << "a uint64 must sit on a multiple of " << alignof(std::uint64_t) << '\n';   //#alignof

    std::uint8_t misatoState {0};
    misatoState |= flagHasEaten;   //#seton
    misatoState |= flagIsIndoors;
    misatoState &= static_cast<std::uint8_t>(~flagIsIndoors);   //#setoff
    misatoState ^= flagIsAsleep;   //#flip
    bool hasEaten {(misatoState & flagHasEaten) != 0};   //#test
    std::uint8_t fourthBit {static_cast<std::uint8_t>(1u << 3)};   //#shift

    DoorSensor catFlap {};
    catFlap.isOpen = 1;   //#usebitfield
    catFlap.batteryLevel = 9;

    std::uint32_t price {15025};
    const unsigned char* rawBytes {reinterpret_cast<const unsigned char*>(&price)};   //#reinterpret
    std::cout << "first byte of 15025 in memory: " << static_cast<int>(rawBytes[0]) << '\n';

    const int sealedGrams {50};
    const int* readOnly {&sealedGrams};
    int* writable {const_cast<int*>(readOnly)};   //#constcast

    NumberOrBytes both {};
    both.number = 15025;   //#useunion

    LapCounter counter;
    std::cout << hasEaten << ' ' << static_cast<int>(misatoState) << ' ' << static_cast<int>(fourthBit)
              << ' ' << static_cast<int>(catFlap.batteryLevel) << ' ' << (writable != nullptr)
              << ' ' << both.number << ' ' << sizeof(DoorSensor) << ' ' << alignof(LapCounter)
              << ' ' << counter.laps << '\n';
    return 0;
}
