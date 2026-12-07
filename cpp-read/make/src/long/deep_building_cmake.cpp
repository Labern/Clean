cmake_minimum_required(VERSION 3.20)   //#minimum
project(cats LANGUAGES CXX)   //#project

set(CMAKE_CXX_STANDARD 20)   //#standard
set(CMAKE_CXX_STANDARD_REQUIRED ON)   //#standard
set(CMAKE_CXX_EXTENSIONS OFF)   //#standard

add_executable(cats main.cpp cat.cpp)   //#target
target_compile_options(cats PRIVATE -Wall -Wextra)   //#options
