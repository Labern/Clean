namespace std
{
    template<class InputIt, class T>   //#findtemplate
    constexpr InputIt find(InputIt first, InputIt last, const T& value);   //#find

    template<class T, class Allocator = allocator<T>>   //#vectortemplate
    class vector
    {
    public:
        using reference = T&;   //#alias

        template<class... Args>   //#pack
        constexpr reference emplace_back(Args&&... args);   //#emplace
    };
}
