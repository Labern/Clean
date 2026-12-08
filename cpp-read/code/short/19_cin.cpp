// Build:  clang++ -std=c++20 19_cin.cpp -o 19_cin
#include <iostream>   // std::cin, std::cout, and std::istream, the type of std::cin
#include <string>     // std::string, and std::getline: reads one whole line

struct Order
{
    std::string side;
    int quantity {0};
    int priceInPence {0};
};

std::istream&
operator>>(std::istream& input, Order& order)
{
    input >> order.side >> order.quantity >> order.priceInPence;
    return input;
}

int main()
{
    std::string traderName {};
    std::getline(std::cin, traderName);

    Order nextOrder {};
    int ordersRead {0};
    int totalQuantity {0};
    while (std::cin >> nextOrder)
    {
        ++ordersRead;
        totalQuantity = totalQuantity + nextOrder.quantity;
        std::cout << nextOrder.side << " " << nextOrder.quantity;
        std::cout << " at " << nextOrder.priceInPence << "\n";
    }

    std::cout << traderName << " sent " << ordersRead << " orders, ";
    std::cout << totalQuantity << " in all\n";
    if (!std::cin.eof())
    {
        std::cout << "reading stopped at something that was not an order\n";
    }
    return 0;
}
