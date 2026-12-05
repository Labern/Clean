// DRILL 19: streams
// Text in and out: std::cin for input, std::cout for results, std::cerr for complaints, and
// std::getline to take the input a line at a time.
// Notice: the while condition is the read itself. It turns false when the input ends.
// Q: What happens to the line `BUY one 100`, and which stream does it go to?

#include <cstdint>
#include <iostream>
#include <sstream>
#include <string>

int main()
{
    std::string line;
    int count = 0;
    while (std::getline(std::cin, line))
    {
        // >> splits on spaces, and fails if a field cannot be read as its type.
        std::istringstream fields{line};
        std::string side;
        std::uint64_t id = 0;
        std::int64_t price = 0;
        if (fields >> side >> id >> price)
        {
            // '\n' ends the line. std::endl also forces the output out, which is slow in a loop.
            std::cout << side << " order " << id << " at " << price << '\n';
            ++count;
        }
        else
        {
            std::cerr << "cannot read: " << line << '\n';
        }
    }
    if (count == 0)
    {
        std::cerr << "no orders read; try: echo \"BUY 1 100\" | ./19_streams\n";
    }
    std::cout << count << " orders read" << std::endl;
}
