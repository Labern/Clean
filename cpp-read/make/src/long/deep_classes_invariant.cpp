// Build:  clang++ -std=c++20 deep_classes_invariant.cpp -o deep_classes_invariant
#include <iostream>   // std::cout: prints text to the terminal

class BatteryPack
{
public:
    static constexpr int maximumPercent {100};   //#limit

private:
    int chargePercent_ {50};
    int chargeLimitPercent_ {90};

    static int clamp(int value, int lowest, int highest)   //#helper
    {
        if (value < lowest)
        {
            return lowest;
        }
        if (value > highest)
        {
            return highest;
        }
        return value;
    }

public:
    BatteryPack() = default;

    explicit BatteryPack(int startingPercent)
        : chargePercent_ {clamp(startingPercent, 0, maximumPercent)}   //#ctor
    {
    }

    bool setChargeLimit(int requestedPercent)   //#setter
    {
        if (requestedPercent < 50 || requestedPercent > maximumPercent)
        {
            return false;
        }
        chargeLimitPercent_ = requestedPercent;
        return true;
    }

    void charge(int addedPercent)   //#charge
    {
        chargePercent_ = clamp(chargePercent_ + addedPercent, 0, chargeLimitPercent_);
    }

    int chargePercent() const
    {
        return chargePercent_;
    }

    friend bool sameCharge(const BatteryPack& left, const BatteryPack& right);   //#friend
};

bool sameCharge(const BatteryPack& left, const BatteryPack& right)
{
    return left.chargePercent_ == right.chargePercent_;   //#friendbody
}

int main()
{
    BatteryPack modelS {250};   //#clamped
    BatteryPack spareModule;

    std::cout << modelS.chargePercent() << '\n';
    std::cout << spareModule.setChargeLimit(140) << ' ' << spareModule.setChargeLimit(80) << '\n';   //#refuse

    spareModule.charge(70);   //#capped
    std::cout << spareModule.chargePercent() << ' ' << sameCharge(modelS, spareModule) << '\n';
    // modelS.chargePercent_ = 300;      does not compile: the member is private   //#private
    return 0;
}
