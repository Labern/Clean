namespace std
{
    template<class InputIt, class T>
    constexpr InputIt find(InputIt first, InputIt last, const T& value);

    template<class T, class Allocator = allocator<T>>
    class vector
    {
    public:
        using reference = T&;

        template<class... Args>
        constexpr reference emplace_back(Args&&... args);
    };
}
