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

option(OB_SANITIZE "Build with AddressSanitizer and UndefinedBehaviorSanitizer" OFF)

# Every warning is an error. A warning that is allowed to stay teaches everyone to
# stop reading warnings.
add_library(ob_warnings INTERFACE)
target_compile_options(ob_warnings INTERFACE
  -Wall -Wextra -Wpedantic -Wconversion -Wsign-conversion -Wshadow
  -Wnon-virtual-dtor -Wold-style-cast -Wcast-align -Woverloaded-virtual -Werror)

if(OB_SANITIZE)
  target_compile_options(ob_warnings INTERFACE -fsanitize=address,undefined -fno-omit-frame-pointer)
  target_link_options(ob_warnings INTERFACE -fsanitize=address,undefined)
endif()

# Which engine to build: the reference in engine/, or your own in mine/
# (cmake -S . -B build-mine -DOB_ENGINE_DIR=mine). The tests are the same either way.
set(OB_ENGINE_DIR engine CACHE PATH "Directory that holds include/ob and src")

# The engine as a library, so the program, the tests and the benchmark all link the
# same code.
add_library(ob STATIC
  ${OB_ENGINE_DIR}/src/price_level.cpp
  ${OB_ENGINE_DIR}/src/order_book.cpp
  ${OB_ENGINE_DIR}/src/balance.cpp
  ${OB_ENGINE_DIR}/src/account.cpp
  ${OB_ENGINE_DIR}/src/exchange.cpp
  ${OB_ENGINE_DIR}/src/protocol.cpp
  ${OB_ENGINE_DIR}/src/journal.cpp
  ${OB_ENGINE_DIR}/src/engine.cpp
  ${OB_ENGINE_DIR}/src/log.cpp)
target_include_directories(ob PUBLIC ${OB_ENGINE_DIR}/include)
target_link_libraries(ob PRIVATE ob_warnings)

add_executable(orderbook ${OB_ENGINE_DIR}/src/main.cpp)
target_link_libraries(orderbook PRIVATE ob ob_warnings)

add_executable(ob_bench engine/bench/bench.cpp)
target_link_libraries(ob_bench PRIVATE ob ob_warnings)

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

  add_executable(ob_tests
    engine/tests/test_price_level.cpp
    engine/tests/test_order_book.cpp
    engine/tests/test_balance.cpp
    engine/tests/test_account.cpp
    engine/tests/test_exchange.cpp
    engine/tests/test_storm.cpp
    engine/tests/test_protocol.cpp
    engine/tests/test_engine.cpp
    engine/tests/test_replay.cpp)
  target_link_libraries(ob_tests PRIVATE ob ob_warnings Catch2::Catch2WithMain)
  add_test(NAME ob_tests COMMAND ob_tests)
endif()

# Drills: one small program per file, built with the same warnings.
file(GLOB DRILLS CONFIGURE_DEPENDS ${CMAKE_SOURCE_DIR}/drills/*.cpp)
foreach(source ${DRILLS})
  get_filename_component(name ${source} NAME_WE)
  add_executable(drill_${name} ${source})
  target_link_libraries(drill_${name} PRIVATE ob_warnings)
endforeach()
