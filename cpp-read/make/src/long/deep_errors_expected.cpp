// Build:  g++ -std=c++23 deep_errors_expected.cpp -o deep_errors_expected
#include <expected>   // std::expected and std::unexpected: a value, or the reason there is none
#include <iostream>   // std::cout: prints text to the terminal
#include <string>     // std::string: text that owns its own memory

enum class OrderError
{
    BadQuantity,
    BadPrice,
    NotEnoughCash
};

struct Order
{
    int quantity;
    int price;
};

std::expected<Order, OrderError> checkQuantity(Order order)   //#step
{
    if (order.quantity <= 0)
    {
        return std::unexpected {OrderError::BadQuantity};
    }
    return order;
}

std::expected<Order, OrderError> checkPrice(Order order)
{
    if (order.price <= 0)
    {
        return std::unexpected {OrderError::BadPrice};
    }
    return order;
}

std::expected<int, OrderError> reserveCash(Order order)   //#laststep
{
    int cost {order.quantity * order.price};
    if (cost > 50000)
    {
        return std::unexpected {OrderError::NotEnoughCash};
    }
    return cost;
}

[[nodiscard]] std::expected<int, OrderError> place(Order order)   //#chain
{
    return checkQuantity(order)   //#chain
        .and_then(checkPrice)   //#chain
        .and_then(reserveCash);   //#chain
}

std::string describe(OrderError error)
{
    switch (error)
    {
        case OrderError::BadQuantity:
            return "bad quantity";
        case OrderError::BadPrice:
            return "bad price";
        case OrderError::NotEnoughCash:
            return "not enough cash";
    }
    return "unknown";
}

void report(std::expected<int, OrderError> outcome)
{
    if (outcome.has_value())   //#check
    {
        std::cout << "  placed, cost " << outcome.value() << '\n';
    }
    else
    {
        std::cout << "  refused: " << describe(outcome.error()) << '\n';   //#error
    }
}

int main()
{
    report(place(Order {10, 1005}));
    report(place(Order {0, 1005}));
    report(place(Order {10, -5}));
    report(place(Order {100, 1005}));
    return 0;
}
