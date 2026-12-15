cmake_minimum_required(VERSION 3.20)
project(cpp_drills CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_EXPORT_COMPILE_COMMANDS ON)

# One executable per drill. Drop a new foo.cpp in here and it becomes target `foo`.
# inone.cpp is a reference read (Learn X in Y minutes), not compilable, so it's skipped.
file(GLOB DRILLS CONFIGURE_DEPENDS ${CMAKE_SOURCE_DIR}/*.cpp)
list(REMOVE_ITEM DRILLS ${CMAKE_SOURCE_DIR}/inone.cpp)
foreach(src ${DRILLS})
  get_filename_component(name ${src} NAME_WE)
  add_executable(${name} ${src})
endforeach()
