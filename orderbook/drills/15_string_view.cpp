// DRILL 15: std::string_view
// A pointer and a length looking into text that something else owns: pass it and slice it
// without copying a character.
// Notice: from_chars reports through its return value. It never throws and never skips spaces.
// Q: from_chars does read the 12 out of "12x". Which test rejects it all the same?

#include <charconv>
#include <cstdint>
#include <initializer_list>
#include <iostream>
#include <optional>
#include <string_view>
#include <system_error>

[[nodiscard]] std::optional<std::uint32_t> parse_quantity(std::string_view text) noexcept
{
    std::uint32_t value = 0;
    const char* const end = text.data() + text.size();
    const auto [stopped, error] = std::from_chars(text.data(), end, value);
    if (error != std::errc{} || stopped != end)
    {
        return std::nullopt; // not a number, too big for 32 bits, or something after the digits
    }
    return value;
}

int main()
{
    const std::string_view line = "BUY 300";
    const auto space = line.find(' ');
    const std::string_view verb = line.substr(0, space); // no copy: verb looks into line
    std::cout << verb << ' ' << parse_quantity(line.substr(space + 1)).value_or(0) << '\n';

    for (const std::string_view text : {"300", "12x", "4294967296", ""})
    {
        std::cout << '"' << text << "\" " << (parse_quantity(text) ? "ok" : "rejected") << '\n';
    }
}
