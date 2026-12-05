// DRILL 20: copy and move
// A copy duplicates the contents; a move hands them over and leaves the source with nothing
// worth reading. Move when the source is finished with.
// Notice: std::move moves nothing by itself. It only gives permission for the move to happen.
// Q: After the move, which vector owns the block of memory that orders allocated?

#include <cstdint>
#include <iostream>
#include <utility>
#include <vector>

int main()
{
    std::vector<std::uint64_t> orders{11, 12, 13};
    const std::uint64_t* const block = orders.data();
    std::cout << std::boolalpha;

    const std::vector<std::uint64_t> copy = orders; // a second block, every element duplicated
    std::cout << "copy uses the same block? " << (copy.data() == block) << '\n';

    const std::vector<std::uint64_t> moved = std::move(orders); // the block changes hands
    std::cout << "moved uses the same block? " << (moved.data() == block) << '\n';

    // A moved-from object is valid, but what it holds is unspecified. Assign to it or let it
    // be destroyed; read nothing from it before then.
    orders = {21, 22};
    std::cout << "orders, assigned afresh: size " << orders.size() << '\n';
}
