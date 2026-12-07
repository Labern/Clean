// Build:  clang++ -std=c++20 deep_special_vector.cpp -o deep_special_vector
#include <algorithm>          // std::copy: copies a run of elements
#include <initializer_list>   // std::initializer_list: the type a brace list becomes
#include <iostream>           // std::cout: prints text to the terminal
#include <utility>            // std::move: marks an object as one whose insides may be taken

class Vector
{
private:
    int size_ {0};
    double* elements_ {nullptr};

public:
    explicit Vector(int size)
        : size_ {size}
        , elements_ {new double [size] {}}
    {
        std::cout << "  constructor taking a size\n";
    }

    Vector(std::initializer_list<double> values)
        : size_ {static_cast<int>(values.size())}
        , elements_ {new double [values.size()]}
    {
        std::copy(values.begin(), values.end(), elements_);
        std::cout << "  list constructor\n";
    }

    Vector(const Vector& other)
        : size_ {other.size_}
        , elements_ {new double [other.size_]}
    {
        std::copy(other.elements_, other.elements_ + other.size_, elements_);
        std::cout << "  copy constructor\n";
    }

    Vector(Vector&& dying)
        : size_ {dying.size_}
        , elements_ {dying.elements_}
    {
        dying.size_ = 0;
        dying.elements_ = nullptr;
        std::cout << "  move constructor\n";
    }

    ~Vector()
    {
        delete[] elements_;
        std::cout << "  destructor\n";
    }

    Vector&
    operator=(const Vector& other)
    {
        double* fresh {new double [other.size_]};
        std::copy(other.elements_, other.elements_ + other.size_, fresh);
        delete[] elements_;
        elements_ = fresh;
        size_ = other.size_;
        std::cout << "  copy assignment\n";
        return *this;
    }

    Vector&
    operator=(Vector&& dying)
    {
        delete[] elements_;
        elements_ = dying.elements_;
        size_ = dying.size_;
        dying.elements_ = nullptr;
        dying.size_ = 0;
        std::cout << "  move assignment\n";
        return *this;
    }

    Vector&
    operator=(std::initializer_list<double> values)
    {
        double* fresh {new double [values.size()]};
        std::copy(values.begin(), values.end(), fresh);
        delete[] elements_;
        elements_ = fresh;
        size_ = static_cast<int>(values.size());
        std::cout << "  list assignment\n";
        return *this;
    }

    int size() const
    {
        return size_;
    }
};

int main()
{
    std::cout << "Vector lapTimes (3);\n";
    Vector lapTimes (3);

    std::cout << "Vector mealGrams {40.0, 35.0, 50.0};\n";
    Vector mealGrams {40.0, 35.0, 50.0};

    std::cout << "Vector mealCopy = mealGrams;\n";
    Vector mealCopy = mealGrams;

    std::cout << "Vector mealTaken {std::move(mealCopy)};\n";
    Vector mealTaken {std::move(mealCopy)};

    std::cout << "lapTimes = mealGrams;\n";
    lapTimes = mealGrams;

    std::cout << "lapTimes = std::move(mealTaken);\n";
    lapTimes = std::move(mealTaken);

    std::cout << "lapTimes = {91.8, 92.4};\n";
    lapTimes = {91.8, 92.4};

    std::cout << lapTimes.size() << ' ' << mealGrams.size() << ' ' << mealCopy.size() << '\n';
    std::cout << "the closing brace of main\n";
    return 0;
}
