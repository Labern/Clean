cmake_minimum_required(VERSION 3.24)
project(orderbook VERSION 1.0 LANGUAGES CXX)

# C++23, for std::expected: an error is returned as a value, and the type says so.
# Everything else in the engine is plain C++ that would compile as C++20.
set(CMAKE_CXX_STANDARD 23)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS OFF)
set(CMAKE_EXPORT_COMPILE_COMMANDS ON)

if(NOT CMAKE_BUILD_TYPE AND NOT CMAKE_CONFIGURATION_TYPES)
  set(CMAKE_BUILD_TYPE Release)
endif()

option(ORDERBOOK_SANITIZE "Build with AddressSanitizer and UndefinedBehaviorSanitizer" OFF)

# Every warning is an error. A warning that is allowed to stay teaches everyone to
# stop reading warnings.
add_library(orderbook_warnings INTERFACE)
target_compile_options(orderbook_warnings INTERFACE
  -Wall -Wextra -Wpedantic -Wconversion -Wsign-conversion -Wshadow
  -Wnon-virtual-dtor -Wold-style-cast -Wcast-align -Woverloaded-virtual -Werror)

if(ORDERBOOK_SANITIZE)
  target_compile_options(orderbook_warnings INTERFACE
    -fsanitize=address,undefined -fno-omit-frame-pointer)
  target_link_options(orderbook_warnings INTERFACE -fsanitize=address,undefined)
endif()

# The engine as a library, so the program, the tests and the benchmark all link the
# same code.
add_library(orderbook_engine STATIC
  src/price_level.cpp
  src/order_book.cpp
  src/balance.cpp
  src/account.cpp
  src/exchange.cpp
  src/protocol.cpp
  src/journal.cpp
  src/engine.cpp
  src/log.cpp)
target_include_directories(orderbook_engine PUBLIC include)
target_link_libraries(orderbook_engine PRIVATE orderbook_warnings)

add_executable(orderbook src/main.cpp)
target_link_libraries(orderbook PRIVATE orderbook_engine orderbook_warnings)

add_executable(orderbook_bench bench/bench.cpp)
target_link_libraries(orderbook_bench PRIVATE orderbook_engine orderbook_warnings)

# Tests: Catch2 version 3. Use an installed copy if there is one (brew install
# catch2); otherwise download it.
include(CTest)
if(BUILD_TESTING)
  find_package(Catch2 3 QUIET)
  if(NOT Catch2_FOUND)
    include(FetchContent)
    FetchContent_Declare(Catch2
      GIT_REPOSITORY https://github.com/catchorg/Catch2.git
      GIT_TAG v3.7.1)
    FetchContent_MakeAvailable(Catch2)
  endif()

  add_executable(orderbook_tests
    tests/test_price_level.cpp
    tests/test_order_book.cpp
    tests/test_balance.cpp
    tests/test_account.cpp
    tests/test_exchange.cpp
    tests/test_storm.cpp
    tests/test_protocol.cpp
    tests/test_engine.cpp
    tests/test_replay.cpp)
  target_link_libraries(orderbook_tests PRIVATE
    orderbook_engine orderbook_warnings Catch2::Catch2WithMain)
  add_test(NAME orderbook_tests COMMAND orderbook_tests)
endif()
