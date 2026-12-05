// Account: one trader's cash and shares.

#include "orderbook/account.h"

#include <catch2/catch_test_macros.hpp>

using namespace orderbook;

TEST_CASE("an account holds cash and a separate balance for each stock")
{
    Account account;
    account.cash().deposit(5000);
    account.holding(2).deposit(40);

    CHECK(account.cash().available() == 5000);
    CHECK(account.holding(2).available() == 40);
    CHECK(account.holding(0).available() == 0); // never touched: zero
    CHECK(account.holdings().size() == 3);
}

TEST_CASE("a holding is created at zero the first time it is asked for")
{
    Account account;

    CHECK(account.holdings().empty());
    CHECK(account.holding(1).total() == 0);
    CHECK(account.holdings().size() == 2);
}
