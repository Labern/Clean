// Build:  clang++ -std=c++20 deep_templates_outside.cpp -o deep_templates_outside
#include <iostream>   // std::cout: prints text to the terminal

template<typename T>
class Vector
{
private:
    int size_ {0};
    T* elements_ {nullptr};

public:
    explicit Vector(int size);
    ~Vector();

    Vector(const Vector& other) = delete;

    Vector&
    operator=(const Vector& other) = delete;

    T& at(int index);
    int size() const;
};

template<typename T>
Vector<T>::Vector(int size)
    : size_ {size}
    , elements_ {new T [size] {}}
{
}

template<typename T>
Vector<T>::~Vector()
{
    delete[] elements_;
}

template<typename T>
T& Vector<T>::at(int index)
{
    return elements_[index];
}

template<typename T>
int Vector<T>::size() const
{
    return size_;
}

int main()
{
    Vector<int> mealGrams (3);
    Vector<double> lapSeconds (2);

    mealGrams.at(0) = 40;
    lapSeconds.at(1) = 91.8;

    std::cout << mealGrams.size() << ' ' << mealGrams.at(0) << ' ' << lapSeconds.at(1) << '\n';
    return 0;
}
