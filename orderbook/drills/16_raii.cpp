// DRILL 16: RAII
// Resource acquisition is initialisation: acquire in the constructor, release in the destructor,
// and the closing brace tidies up on every way out of the scope, an exception included.
// Notice: main never asks for anything to be released. Watch where the unlock lines appear.
// Q: In which order are accounts 7 and 9 unlocked, and what decides it?

#include <cstdint>
#include <iostream>
#include <memory>

class AccountLock
{
public:
    explicit AccountLock(std::uint32_t id)
        : id_(id)
    {
        std::cout << "lock " << id_ << '\n';
    }
    ~AccountLock() { std::cout << "unlock " << id_ << '\n'; }

    // One owner only: a copy would unlock the same account a second time.
    AccountLock(const AccountLock&) = delete;
    AccountLock& operator=(const AccountLock&) = delete;

private:
    std::uint32_t id_;
};

int main()
{
    const AccountLock buyer{7};
    {
        const AccountLock seller{9};
        std::cout << "both locked\n";
    } // seller's destructor runs here

    // The rule of zero: a class built from members like this one needs no destructor of its own.
    const std::unique_ptr<AccountLock> owned = std::make_unique<AccountLock>(11);
    std::cout << "end of main\n";
}
