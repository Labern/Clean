// How fast is it? A million orders through the exchange, timed one by one.
//
//   ./build/orderbook_bench            a million orders
//   ./build/orderbook_bench 5000000    five million
//
// The flow is two-sided around a slowly drifting price, with cancels mixed in at
// about the rate real markets see: most orders never trade.

#include "orderbook/engine.h"
#include "orderbook/exchange.h"
#include "orderbook/protocol.h"

#include <algorithm>
#include <charconv>
#include <chrono>
#include <cstdint>
#include <cstdio>
#include <cstring>
#include <optional>
#include <random>
#include <string>
#include <variant>
#include <vector>

namespace
{

using Clock = std::chrono::steady_clock;

constexpr orderbook::AccountId accounts = 100;

struct Step
{
    orderbook::NewOrder order;
    bool cancel;
};

std::vector<Step> make_flow(std::size_t count)
{
    std::mt19937_64 random{42};
    std::vector<Step> flow;
    flow.reserve(count);

    orderbook::Price mid = 10'000;
    for (std::size_t i = 0; i < count; ++i)
    {
        if (random() % 64 == 0)
        {
            mid += static_cast<orderbook::Price>(random() % 3) - 1; // drift by -1, 0 or +1
        }

        orderbook::NewOrder order{};
        order.id = i + 1;
        order.account = static_cast<orderbook::AccountId>(random() % accounts + 1);
        order.symbol = 0;
        order.side = random() % 2 == 0 ? orderbook::Side::Buy : orderbook::Side::Sell;
        order.quantity = static_cast<orderbook::Quantity>(random() % 100 + 1);
        order.type = orderbook::OrderType::Limit;
        order.time_in_force = orderbook::TimeInForce::GoodTillCancel;

        // Most orders join the book a few pence away from the middle; a few cross it.
        const auto distance = static_cast<orderbook::Price>(random() % 20) - 2;
        order.price = order.side == orderbook::Side::Buy ? mid - distance : mid + distance;

        flow.push_back(Step{order, random() % 10 < 7}); // 70% are cancelled later
    }
    return flow;
}

orderbook::Exchange funded_exchange()
{
    orderbook::Exchange exchange;
    (void)exchange.add_symbol("PEN", 1);
    for (orderbook::AccountId id = 1; id <= accounts; ++id)
    {
        (void)exchange.deposit(orderbook::Deposit{id, std::nullopt, 1'000'000'000'000'000});
        (void)exchange.deposit(orderbook::Deposit{id, orderbook::SymbolId{0}, 1'000'000'000'000});
    }
    return exchange;
}

void report(const char* name, std::size_t operations, Clock::duration elapsed)
{
    const double seconds = std::chrono::duration<double>(elapsed).count();
    std::printf("%-28s %10zu operations  %7.3f s  %6.2f million/s  %5.0f ns each\n", name,
                operations, seconds, static_cast<double>(operations) / seconds / 1e6,
                seconds * 1e9 / static_cast<double>(operations));
}

} // namespace

int main(int argc, char** argv)
{
    std::size_t count = 1'000'000;
    if (argc > 1)
    {
        std::from_chars(argv[1], argv[1] + std::strlen(argv[1]), count);
    }
    const std::vector<Step> flow = make_flow(count);

    // 1. The exchange called directly: validation, reservation, matching, settlement.
    {
        orderbook::Exchange exchange = funded_exchange();
        std::vector<orderbook::Event> events;
        std::vector<std::uint32_t> latency;
        latency.reserve(count);
        std::size_t operations = 0;
        std::size_t trades = 0;

        const Clock::time_point start = Clock::now();
        for (const Step& step : flow)
        {
            events.clear();
            const Clock::time_point before = Clock::now();
            (void)exchange.submit(step.order, events);
            const Clock::time_point after = Clock::now();
            latency.push_back(static_cast<std::uint32_t>(
                std::chrono::duration_cast<std::chrono::nanoseconds>(after - before).count()));
            trades += static_cast<std::size_t>(
                std::count_if(events.begin(), events.end(), [](const orderbook::Event& event)
                              { return std::holds_alternative<orderbook::Trade>(event); }));
            ++operations;

            if (step.cancel)
            {
                events.clear();
                (void)exchange.cancel(orderbook::CancelOrder{step.order.id, step.order.account, 0},
                                      events);
                ++operations;
            }
        }
        const Clock::duration elapsed = Clock::now() - start;

        report("exchange (in process)", operations, elapsed);

        std::sort(latency.begin(), latency.end());
        const auto at = [&](double fraction) {
            return latency[static_cast<std::size_t>(static_cast<double>(latency.size() - 1) *
                                                    fraction)];
        };
        std::printf("  one order, start to finish: median %u ns, 99%% under %u ns, "
                    "99.9%% under %u ns, worst %u ns\n",
                    at(0.50), at(0.99), at(0.999), latency.back());
        std::printf("  %zu trades; %zu price levels in the book at the end\n", trades,
                    exchange.symbol(0)->book.bids().size() +
                        exchange.symbol(0)->book.asks().size());
    }

    // 2. The same flow as text through Engine::handle: parse, apply, format.
    {
        std::vector<std::string> lines;
        lines.reserve(count * 2);
        for (const Step& step : flow)
        {
            const orderbook::NewOrder& order = step.order;
            lines.push_back(std::string{order.side == orderbook::Side::Buy ? "BUY " : "SELL "} +
                            std::to_string(order.id) + ' ' + std::to_string(order.account) +
                            " PEN " + std::to_string(order.quantity) + ' ' +
                            orderbook::format_money(order.price));
            if (step.cancel)
            {
                lines.push_back("CANCEL " + std::to_string(order.id) + ' ' +
                                std::to_string(order.account) + " PEN");
            }
        }

        orderbook::Engine engine;
        std::string out;
        engine.handle("SYMBOL PEN 0.01", out);
        for (orderbook::AccountId id = 1; id <= accounts; ++id)
        {
            engine.handle("DEPOSIT " + std::to_string(id) + " GBP 10000000000000.00", out);
            engine.handle("DEPOSIT " + std::to_string(id) + " PEN 1000000000000", out);
        }

        const Clock::time_point start = Clock::now();
        for (const std::string& line : lines)
        {
            out.clear();
            engine.handle(line, out);
        }
        report("engine (text in, text out)", lines.size(), Clock::now() - start);
    }

    return 0;
}
