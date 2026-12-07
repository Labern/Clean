// Build:  clang++ -std=c++20 deep_machine_layout.cpp -o deep_machine_layout
#include <bit>        // std::bit_cast: the same bits as another type; std::endian: this machine's byte order
#include <cstddef>    // offsetof: where a member sits inside its struct
#include <cstdint>    // std::uint8_t, std::uint32_t, std::uint64_t: whole numbers of an exact size
#include <cstring>    // std::memcpy: copies raw bytes
#include <iostream>   // std::cout: prints text to the terminal

struct Wasteful   //#wasteful
{
    std::uint8_t side;
    std::uint64_t price;
    std::uint8_t flags;
    std::uint32_t quantity;
};

struct Packed   //#packed
{
    std::uint64_t price;
    std::uint32_t quantity;
    std::uint8_t side;
    std::uint8_t flags;
};

int main()
{
    std::cout << sizeof(Wasteful) << ' ' << sizeof(Packed) << '\n';   //#sizes
    std::cout << offsetof(Wasteful, side) << ' ' << offsetof(Wasteful, price) << ' '
              << offsetof(Wasteful, flags) << ' ' << offsetof(Wasteful, quantity) << '\n';   //#offsets

    float lapSeconds {91.8f};
    std::uint32_t lapBits {std::bit_cast<std::uint32_t>(lapSeconds)};   //#bitcast
    std::cout << std::hex << lapBits << std::dec << '\n';

    std::uint32_t cellMillivolts {4200};
    unsigned char wireBytes [4] {};
    std::memcpy(wireBytes, &cellMillivolts, sizeof(cellMillivolts));   //#memcpy
    std::cout << static_cast<int>(wireBytes[0]) << ' ' << static_cast<int>(wireBytes[1]) << ' '
              << static_cast<int>(wireBytes[3]) << ' ' << (std::endian::native == std::endian::little) << '\n';   //#endian

    std::uint32_t readBack {0};
    std::memcpy(&readBack, wireBytes, sizeof(readBack));   //#readback
    std::cout << readBack << '\n';
    return 0;
}
