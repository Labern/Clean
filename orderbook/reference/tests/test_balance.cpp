// Balance: available and reserved, and the only ways to move between them.

#include "orderbook/balance.h"

#include <catch2/catch_test_macros.hpp>

using namespace orderbook;

TEST_CASE("a new balance holds nothing")
{
    const Balance balance;

    CHECK(balance.available() == 0);
    CHECK(balance.reserved() == 0);
    CHECK(balance.total() == 0);
}

TEST_CASE("reserving moves money from available to reserved; the total is unchanged")
{
    Balance balance;
    balance.deposit(1000);

    REQUIRE(balance.reserve(300));

    CHECK(balance.available() == 700);
    CHECK(balance.reserved() == 300);
    CHECK(balance.total() == 1000);
}

TEST_CASE("reserving more than is available fails and changes nothing")
{
    Balance balance;
    balance.deposit(1000);
    REQUIRE(balance.reserve(800));

    CHECK_FALSE(balance.reserve(201));

    CHECK(balance.available() == 200);
    CHECK(balance.reserved() == 800);
}

TEST_CASE("the whole balance can be reserved, to the penny")
{
    Balance balance;
    balance.deposit(1000);

    CHECK(balance.reserve(1000));
    CHECK(balance.available() == 0);
}

TEST_CASE("releasing puts reserved money back")
{
    Balance balance;
    balance.deposit(1000);
    REQUIRE(balance.reserve(300));

    balance.release(100);

    CHECK(balance.available() == 800);
    CHECK(balance.reserved() == 200);
}

TEST_CASE("spending removes reserved money for good")
{
    Balance balance;
    balance.deposit(1000);
    REQUIRE(balance.reserve(300));

    balance.spend(300);

    CHECK(balance.reserved() == 0);
    CHECK(balance.total() == 700);
}
