// Build:  clang++ -std=c++20 02_values.cpp -o 02_values
#include <cstdint>    // std::int16_t, std::uint8_t, std::int32_t: whole numbers of an exact size
#include <iostream>   // std::cout: prints text to the terminal

enum class DriveMode : std::uint8_t
{
    Chill,
    Sport,
    Plaid
};

using Millivolts = std::int32_t;

constexpr int wheelsOnTheCar {4};

int main()
{
    std::int16_t cellTemperatureTenths {253};
    const int catsInTheHouse {4};
    auto speedMilesPerHour {62.5};
    DriveMode currentMode {DriveMode::Sport};
    Millivolts cellVoltage {3712};
    int wholeMilesPerHour {static_cast<int>(speedMilesPerHour)};
    bool isMoving {speedMilesPerHour > 0.0};
    unsigned int odometerMiles {41250u};
    double tyrePressureBar {2.9};

    std::cout << "cell temperature: " << cellTemperatureTenths / 10.0 << " C\n";
    std::cout << "cats: " << catsInTheHouse << ", wheels: " << wheelsOnTheCar << '\n';
    std::cout << "speed: " << wholeMilesPerHour << " mph, moving: " << isMoving << '\n';
    std::cout << "mode number: " << static_cast<int>(currentMode) << '\n';
    std::cout << "cell: " << cellVoltage << " mV, odometer: " << odometerMiles
              << ", tyres: " << tyrePressureBar << " bar\n";
    return 0;
}
