#include <stdexcept>
#include <string>
#include <type_traits>

static_assert(std::is_trivially_copyable<int>::value);
std::string *allocate(const char *text)
{
    if (!text)
        throw std::invalid_argument("text");
    return new std::string(text);
}
