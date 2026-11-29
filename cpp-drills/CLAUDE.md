# cpp-drills

C++20 practice drills, one self-contained `.cpp` per drill. Each file becomes its own
CMake executable (see `CMakeLists.txt`; new files are picked up automatically).
`inone.cpp` is reference reading, excluded from the build.

- Build/run in CLion (target = file name), or: `cmake -S . -B build && cmake --build build --target box && ./build/box`
- The originals in `~/Downloads/` are symlinks to these files, so either path edits the same file.
- Drills have blanks (`____`) and Q:/A: lines for Labern to fill in — don't fill them unless asked.

## Sub-agents
Delegate fan-out searches, independent parallel work and noisy investigations to sub-agents.
