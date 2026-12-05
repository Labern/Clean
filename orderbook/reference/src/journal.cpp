#include "orderbook/journal.h"

#include <stdexcept>

namespace orderbook
{

Journal::Journal(const std::filesystem::path& path)
    : file_(path, std::ios::out | std::ios::app)
{
    if (!file_)
    {
        throw std::runtime_error("cannot open journal: " + path.string());
    }
}

void Journal::append(std::string_view line)
{
    file_ << line << '\n';
    if (!file_)
    {
        throw std::runtime_error("cannot write to journal");
    }
}

void Journal::flush()
{
    file_.flush();
    if (!file_)
    {
        throw std::runtime_error("cannot flush journal");
    }
}

} // namespace orderbook
