// Build:  clang++ -std=c++20 deep_ownership_resource.cpp -o deep_ownership_resource
#include <cstdio>      // std::FILE, std::fopen, std::fputs, std::fclose: C's file functions
#include <iostream>    // std::cout: prints text to the terminal
#include <stdexcept>   // std::runtime_error: an exception that carries a message

class DiaryFile
{
private:
    std::FILE* file_;

public:
    explicit DiaryFile(const char* path)
        : file_ {std::fopen(path, "w")}   //#acquire
    {
        std::cout << "  file opened\n";
    }

    ~DiaryFile()
    {
        if (file_ != nullptr)
        {
            std::fclose(file_);   //#release
        }
        std::cout << "  file closed\n";
    }

    DiaryFile(const DiaryFile& other) = delete;   //#nocopy

    DiaryFile&
    operator=(const DiaryFile& other) = delete;   //#nocopy

    void write(const char* line)
    {
        if (file_ != nullptr)
        {
            std::fputs(line, file_);
        }
    }
};

void normalReturn()
{
    DiaryFile diary {"feeding_diary.txt"};
    diary.write("Misato 40\n");
}   //#normal

void earlyReturn(bool nothingToWrite)
{
    DiaryFile diary {"feeding_diary.txt"};
    if (nothingToWrite)
    {
        return;   //#early
    }
    diary.write("Pen Pen 35\n");
}

void leavesByException()
{
    DiaryFile diary {"feeding_diary.txt"};
    throw std::runtime_error {"the scales are broken"};   //#throw
}

int main()
{
    std::cout << "normalReturn();\n";
    normalReturn();

    std::cout << "earlyReturn(true);\n";
    earlyReturn(true);

    std::cout << "leavesByException();\n";
    try
    {
        leavesByException();
    }
    catch (const std::runtime_error& problem)
    {
        std::cout << "  caught: " << problem.what() << '\n';   //#caught
    }
    return 0;
}
