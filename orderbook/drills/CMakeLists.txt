cmake_minimum_required(VERSION 3.24)
project(orderbook_drills LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 23)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS OFF)

# One small program per file: 08_map.cpp becomes the program 08_map.
file(GLOB DRILLS CONFIGURE_DEPENDS ${CMAKE_SOURCE_DIR}/*.cpp)
foreach(source ${DRILLS})
  get_filename_component(name ${source} NAME_WE)
  add_executable(${name} ${source})
  target_compile_options(${name} PRIVATE -Wall -Wextra -Wpedantic -Wconversion -Wsign-conversion -Wshadow -Werror)
endforeach()
