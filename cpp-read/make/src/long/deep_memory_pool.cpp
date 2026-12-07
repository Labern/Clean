// Build:  clang++ -std=c++20 deep_memory_pool.cpp -o deep_memory_pool
#include <array>      // std::array: a fixed-size array that knows its length
#include <cstddef>    // std::size_t: the type of sizes and counts
#include <iostream>   // std::cout: prints text to the terminal

struct Order
{
    int price {0};
    int quantity {0};
    bool inUse {false};
};

class OrderPool
{
private:
    std::array<Order, 4> slots_ {};   //#storage

public:
    Order* take(int price, int quantity)   //#take
    {
        for (std::size_t index {0}; index < slots_.size(); ++index)
        {
            if (slots_[index].inUse == false)
            {
                slots_[index].price = price;
                slots_[index].quantity = quantity;
                slots_[index].inUse = true;
                return &slots_[index];
            }
        }
        return nullptr;   //#full
    }

    void giveBack(Order* order)   //#giveback
    {
        order->inUse = false;
    }

    int inUseCount() const
    {
        int count {0};
        for (std::size_t index {0}; index < slots_.size(); ++index)
        {
            if (slots_[index].inUse)
            {
                count = count + 1;
            }
        }
        return count;
    }
};

int main()
{
    OrderPool pool;   //#pool
    std::cout << sizeof(pool) << " bytes, all inside the pool object\n";

    Order* first {pool.take(1002, 50)};
    Order* second {pool.take(1003, 80)};
    Order* third {pool.take(1004, 40)};
    Order* fourth {pool.take(1005, 10)};
    Order* fifth {pool.take(1006, 99)};   //#fifth

    std::cout << pool.inUseCount() << " in use, fifth is null: " << (fifth == nullptr) << '\n';

    pool.giveBack(second);   //#return
    Order* reused {pool.take(1010, 25)};   //#reuse
    std::cout << (reused == second) << ' ' << reused->price << '\n';

    std::cout << first->price + third->price + fourth->price << '\n';
    return 0;
}
