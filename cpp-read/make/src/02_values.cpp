// Build:  clang++ -std=c++20 02_values.cpp -o 02_values
#include <cstdint>    // std::int16_t, std::uint8_t, std::int32_t: whole numbers of an exact size
#include <iostream>   // std::cout: prints text to the terminal

enum class DriveMode : std::uint8_t   //#enum
{   //#enum
    Chill,   //#enum
    Sport,   //#enum
    Plaid   //#enum
};   //#enum

using Millivolts = std::int32_t;   //#alias

constexpr int wheelsOnTheCar {4};   //#constexpr

int main()
{
    std::int16_t cellTemperatureTenths {253};   //#sized
    const int catsInTheHouse {4};   //#const
    auto speedMilesPerHour {62.5};   //#auto
    DriveMode currentMode {DriveMode::Sport};   //#enumuse
    Millivolts cellVoltage {3712};   //#aliasuse
    int wholeMilesPerHour {static_cast<int>(speedMilesPerHour)};   //#cast
    bool isMoving {speedMilesPerHour > 0.0};   //#bool
    unsigned int odometerMiles {41250u};   //#unsigned
    double tyrePressureBar {2.9};   //#double

    std::cout << "cell temperature: " << cellTemperatureTenths / 10.0 << " C\n";
    std::cout << "cats: " << catsInTheHouse << ", wheels: " << wheelsOnTheCar << '\n';
    std::cout << "speed: " << wholeMilesPerHour << " mph, moving: " << isMoving << '\n';
    std::cout << "mode number: " << static_cast<int>(currentMode) << '\n';
    std::cout << "cell: " << cellVoltage << " mV, odometer: " << odometerMiles
              << ", tyres: " << tyrePressureBar << " bar\n";
    return 0;
}
