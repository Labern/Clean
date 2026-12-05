// DRILL 11: intrusive list
// A linked list whose links live inside the elements, so joining or leaving the queue allocates
// nothing, and an order can leave from the middle without a search.
// Notice: the queue is a ring through a dummy order, so no real order is ever first or last.
// Q: If the queue ended in null pointers instead, what would remove have to check?

#include <cstdint>
#include <iostream>

struct Order
{
    std::uint64_t id = 0;
    Order* prev = nullptr;
    Order* next = nullptr;
};

void push_back(Order& queue, Order& order) noexcept // queue.prev is the last order in line
{
    order.prev = queue.prev;
    order.next = &queue;
    queue.prev->next = &order;
    queue.prev = &order;
}

void remove(Order& order) noexcept
{
    order.prev->next = order.next;
    order.next->prev = order.prev;
}

int main()
{
    Order queue{.id = 0, .prev = &queue, .next = &queue}; // the dummy, linked to itself
    Order orders[]{{.id = 1}, {.id = 2}, {.id = 3}};
    push_back(queue, orders[0]);
    push_back(queue, orders[1]);
    push_back(queue, orders[2]);
    remove(orders[1]);
    for (const Order* order = queue.next; order != &queue; order = order->next)
    {
        std::cout << "order " << order->id << '\n';
    }
}
