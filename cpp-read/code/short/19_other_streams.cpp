// Build:  clang++ -std=c++20 19_other_streams.cpp -o 19_other_streams
#include <fstream>    // std::ofstream, std::ifstream: streams that write and read files
#include <iostream>   // std::cout: prints text to the terminal
#include <sstream>    // std::istringstream: a stream that reads from a string
#include <string>     // std::string, and std::getline: reads one whole line

int main()
{
    std::istringstream lapText {"84012 83456 fast 82977"};
    int lapTime {0};
    int lapsRead {0};
    while (lapText >> lapTime)
    {
        ++lapsRead;
    }
    std::cout << lapsRead << " laps read before the stream failed\n";

    lapText.clear();
    std::string wordInTheWay {};
    lapText >> wordInTheWay >> lapTime;
    std::cout << "skipped \"" << wordInTheWay << "\", then read " << lapTime << "\n";

    {
        std::ofstream journal {"journal.txt"};
        journal << "buy 10 15025\n" << "sell 4 15100\n";
    }

    std::ifstream savedJournal {"journal.txt"};
    std::string line {};
    while (std::getline(savedJournal, line))
    {
        std::cout << "journal: " << line << "\n";
    }
    return 0;
}
