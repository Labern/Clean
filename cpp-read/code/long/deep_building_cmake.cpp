cmake_minimum_required(VERSION 3.20)
project(cats LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS OFF)

add_executable(cats main.cpp cat.cpp)
target_compile_options(cats PRIVATE -Wall -Wextra)
