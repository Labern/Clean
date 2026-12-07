// Build:  clang++ -std=c++20 deep_inheritance_table.cpp -o deep_inheritance_table
#include <iostream>   // std::cout: prints text to the terminal

struct PlainCar
{
    int wheelCount {4};
};

struct VirtualCar
{
    int wheelCount {4};

    virtual ~VirtualCar() = default;

    virtual const char* fuel() const
    {
        return "petrol";
    }
};

struct VirtualModelS : VirtualCar
{
    const char* fuel() const override
    {
        return "electricity";
    }
};

struct HandBuiltCar;

struct FunctionTable
{
    const char* (*fuel)(const HandBuiltCar* car);
};

struct HandBuiltCar
{
    const FunctionTable* table;
    int wheelCount;
};

const char* petrolFuel(const HandBuiltCar*)
{
    return "petrol";
}

const char* electricFuel(const HandBuiltCar*)
{
    return "electricity";
}

const FunctionTable e92Table {petrolFuel};
const FunctionTable modelSTable {electricFuel};

int main()
{
    std::cout << sizeof(PlainCar) << ' ' << sizeof(VirtualCar) << '\n';

    VirtualModelS modelS;
    const VirtualCar& anyCar {modelS};
    std::cout << anyCar.fuel() << '\n';

    HandBuiltCar handE92 {&e92Table, 4};
    HandBuiltCar handModelS {&modelSTable, 4};
    const HandBuiltCar* anyHandCar {&handModelS};
    std::cout << anyHandCar->table->fuel(anyHandCar) << ' ' << handE92.table->fuel(&handE92) << '\n';
    return 0;
}
