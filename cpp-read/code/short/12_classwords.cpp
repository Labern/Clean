// Build:  clang++ -std=c++20 12_classwords.cpp -o 12_classwords
#include <iostream>   // std::cout: prints text to the terminal
#include <string>     // std::string: text that looks after its own memory

class Sensor
{
public:
    using Reading = int;

    virtual ~Sensor() = default;

    [[nodiscard]] virtual Reading read() const = 0;

    virtual std::string name() const
    {
        return "sensor";
    }
};

class TyreSensor final : public Sensor
{
public:
    static constexpr int tyresOnTheCar {4};
    inline static int sensorsMade {0};

    explicit TyreSensor(Reading pressureInMillibar)
        : pressureInMillibar_ {pressureInMillibar}
    {
        ++sensorsMade;
    }

    [[nodiscard]] Reading read() const override
    {
        ++timesRead_;
        return pressureInMillibar_;
    }

    std::string name() const override
    {
        return "tyre sensor";
    }

    static constexpr int millibarPerBar() noexcept
    {
        return 1000;
    }

    int timesRead() const noexcept
    {
        return timesRead_;
    }

    friend bool samePressure(const TyreSensor& left, const TyreSensor& right);

private:
    Reading pressureInMillibar_;
    mutable int timesRead_ {0};
};

bool samePressure(const TyreSensor& left, const TyreSensor& right)
{
    return left.pressureInMillibar_ == right.pressureInMillibar_;
}

int main()
{
    TyreSensor frontLeft {2900};
    TyreSensor frontRight {2900};

    const Sensor& anySensor {frontLeft};
    Sensor::Reading pressure {anySensor.read()};
    std::cout << anySensor.name() << " reads " << pressure << " millibar\n";

    std::cout << "same pressure: " << samePressure(frontLeft, frontRight) << "\n";
    std::cout << "front left was read " << frontLeft.timesRead() << " time\n";
    std::cout << TyreSensor::sensorsMade << " sensors made, for a car with ";
    std::cout << TyreSensor::tyresOnTheCar << " tyres\n";
    std::cout << TyreSensor::millibarPerBar() << " millibar in a bar\n";
    return 0;
}
