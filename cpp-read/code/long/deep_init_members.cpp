// Build:  clang++ -std=c++20 deep_init_members.cpp -o deep_init_members
#include <iostream>   // std::cout: prints text to the terminal
#include <string>     // std::string: text that owns its own memory

struct Announcer
{
    std::string label;

    explicit Announcer(std::string text)
        : label {text}
    {
        std::cout << "  made " << label << '\n';
    }

    ~Announcer()
    {
        std::cout << "  destroyed " << label << '\n';
    }
};

class Kitten
{
private:
    Announcer collar_ {"collar, from the default beside the member"};
    Announcer bowl_;
    Announcer toy_;

public:
    Kitten()
        : bowl_ {"bowl"}
        , toy_ {"toy"}
    {
        std::cout << "  constructor body runs last\n";
    }

    explicit Kitten(std::string collarColour)
        : collar_ {collarColour + " collar, from the list"}
        , bowl_ {"bowl"}
        , toy_ {"toy"}
    {
    }
};

int main()
{
    std::cout << "Kitten misato;\n";
    {
        Kitten misato;
    }
    std::cout << "Kitten penPen {\"red\"};\n";
    {
        Kitten penPen {"red"};
    }
    return 0;
}
