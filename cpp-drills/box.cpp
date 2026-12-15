#include <iostream>
#include <string>
#include <vector>
// #include "box.h"

// Uses some things, uses a class, static functions, member functions,
// a vector of boxes, and range for over them, overloaded constructor functions,
// and organises it correctly.

// Definitions
class Box
{
public:
    // Simple constructor
    Box() {}

    // Overloaded constructor
    explicit Box(int i) : m_width(i), m_length(i), m_height(i) {}
Make
    // Non-cube overloaded constructor
    Box(int width, int length, int height) :
        m_width(width),
        m_length(length),
        m_height(height)
    {}

    // Member function
    int Volume() const
    {
        return m_width * m_length * m_height;
    }

    // Static function, belonging to the class
    static std::string DimensionsOutLoud(const Box& box)
    {
        return "This box has a height of " + std::to_string(box.m_height) + "\n";
    }

    // Member function
    std::string DimensionsOutLoud() const
    {
        // m_height == this->,_height, as it's implied.
        return "This box has a height of " + std::to_string(this->m_height) + "\n";
    }

    // Initial defaults
private:
    int m_width  { 0 };
    int m_length { 0 };
    int m_height { 0 };
};

int main()
{
    // Simple example.
    Box cube {1};
    std::cout << "Static function: " << Box::DimensionsOutLoud(cube);
    std::cout << "Member function: " << cube.DimensionsOutLoud();

    // Non-cube example.
    Box square {1, 2, 17};
    std::cout << "A new example: " << square.DimensionsOutLoud();

    // Create a vector of boxes.
    Box emptyBox;
    std::vector<Box> boxOfBoxes = {cube, square, emptyBox};

    // Range for to iterate over the boxes.
    for (const auto& boxInFocus : boxOfBoxes)
    {
        std::cout << boxInFocus.DimensionsOutLoud();
    }

    return 0;
}