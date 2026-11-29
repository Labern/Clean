// C++ DRILL: read top to bottom. Each section is a step harder than the one before.
// ____ = write the missing code.   Q: = answer in English on the A: line.
// Every library name is written in full (std::...), and named where it is first used.
// Your answers so far are marked (yours).
// Build: make cpp_drill && ./cpp_drill   (C++20)   Expected output is at the bottom.

#include <algorithm>  // std::sort, std::find_if, std::unique_copy
#include <cstddef>    // std::size_t
#include <cstdint>    // std::uint8_t
#include <fstream>    // std::ofstream, std::ifstream
#include <iostream>   // std::cout, std::ostream
#include <iterator>   // std::back_inserter
#include <list>       // std::list
#include <map>        // std::map
#include <memory>     // std::unique_ptr, std::make_unique
#include <optional>   // std::optional, std::nullopt
#include <string>     // std::string
#include <utility>    // std::move
#include <vector>     // std::vector


// --- 1. CONSTANTS ------------------------------------------------------------
// Q: The difference between this and  #define MaxBagSlots 8 ?
// A: (yours) Adds int type; can't change, known at compile time.
//    Fix: #define is compile-time too. The real extra difference: constexpr respects scope.
constexpr int MaxBagSlots = 8;


// --- 2. REFERENCES AND POINTERS ----------------------------------------------
// int&  = reference: another name for the caller's variable. No copy, never empty.
// int*  = pointer: holds an address. Can be nullptr (empty), so check it first.
void heal(int& hp, int amount)
{
    hp += amount;                        // changes the caller's hp
}

void heal_if_alive(int* hp, int amount)
{
    if (hp != nullptr)                   // only if there's something there
        heal(*hp, amount);                   // * = go to the address, change what's there
}


// --- 3. BIT FLAGS ------------------------------------------------------------
// std::uint8_t comes from <cstdint>. Usage: a whole number exactly 8 bits wide (0-255).
// One bit = one yes/no answer. QUEST: never sold. SELLABLE: shop buys it.
// STACKS: copies share one slot (Arrow x40 = one slot).
// A: (yours) 0000 0001, 0000 0010, 0000 0100  (fixed: 0011 is two flags at once)
// Here we don't care about the numerical value, but rather which bit is in play.
// This allows for incredibly memory efficient ways of testing logic.
constexpr std::uint8_t FLAG_QUEST    = 0x01;     // 0000 0001
constexpr std::uint8_t FLAG_SELLABLE = 0x02;     // 0000 0010
constexpr std::uint8_t FLAG_STACKS   = 0x04;     // 0000 0100  (yours)

// set: flags |= f     clear: flags &= ~f     check: (flags & f) != 0
bool has(std::uint8_t flags, std::uint8_t f)
{
    return (flags & f) != 0;
}Y


// --- 4. ENUM CLASS -----------------------------------------------------------
// Names live inside Rarity (Rarity::Common) and never turn into an int on their own.
// Q: Why enum class rather than plain enum?
// A:
enum class Rarity { Common, Rare, Legendary };   // underneath: 0, 1, 2

// static_cast is a keyword, not a library. Usage: an explicit conversion you can see.
int rarity_number(Rarity r)
{
    return ____;
}

// std::string comes from <string>. Usage: text that grows as needed.
std::string rarity_name(Rarity r)
{
    switch (r)
    {
        case Rarity::Common:    return "Common";
        case Rarity::Rare:      return "Rare";
        case ____: return "Legendary";
    }
    return "?";
}


// --- 5. STRUCT ---------------------------------------------------------------
// A struct groups data. Its functions can use the members directly.
struct Item
{
    std::string name;
    int price = 0;
    int count = ____;                       // a new Item is one of itself
    Rarity rarity = Rarity::____;      // the lowest rarity
    std::uint8_t flags = 0;

    // const after () = this function only reads the Item, never changes it
    bool is(std::uint8_t f) const { return has(flags, f); }
    bool can_sell() const { return ____; }
};


// --- 6. VECTOR AND RANGE-FOR -------------------------------------------------
// std::vector comes from <vector>. Usage: a growable array; elements sit side by side.
int total_value(const std::vector<Item>& items)
{
    int total = 0;
    // Q: Why const auto& rather than plain auto?
    // A:
    for (____ i : items)
        total += i.price * i.count;
    return total;
}


// --- 7. OPERATOR OVERLOADING -------------------------------------------------
// a * b calls a.operator*(b). You decide what the symbol means for your type.
struct Vec2
{
    float x = 0;
    float y = 0;

    Vec2 operator*(float s) const { return ____; }
    bool operator==(const Vec2& o) const { return ____; }
};

// std::ostream comes from <iostream>. Usage: any output stream, e.g. std::cout or a file.
// Q: Why return out? (think: std::cout << a << b)
// A:
std::ostream& operator<<(std::ostream& out, const Vec2& v)
{
    return out << "(" << v.x << ", " << v.y << ")";
}


// --- 8. CLASS: PUBLIC, PRIVATE, CONSTRUCTOR ----------------------------------
class Bag
{
public:
    // explicit: an int can't silently become a Bag.
    // : capacity_(slots) is the initialiser list: sets members before the body runs.
    // Q: Say this line in English.
    // A:
    explicit Bag(int slots = MaxBagSlots) : capacity_(slots) {}

    bool add(const Item& item)
    {
        // size() gives std::size_t (unsigned), capacity_ is int, so convert first
        if (static_cast<int>(items_.size()) >= capacity_) return false;
        ____;          // add item to the end
        return true;
    }

    int free_slots() const { return ____; }
    const std::vector<Item>& items() const { return items_; }

private:
    std::vector<Item> items_;              // trailing _ marks a member
    int capacity_;
};


// --- 9. MAP ------------------------------------------------------------------
// std::map comes from <map>. Usage: sorted key -> value pairs; look a value up by its key.
// counts[key] creates the key with 0 if it's missing.
std::map<std::string, int> count_by_rarity(const std::vector<Item>& items)
{
    std::map<std::string, int> counts;
    for (const auto& i : items)
        ____;   // add one to this rarity's count
    return counts;
}


// --- 10. ALGORITHMS AND LAMBDAS ----------------------------------------------
// std::sort comes from <algorithm>. Usage: sorts a range in place.
// A lambda is an unnamed function written inline: [capture](params) { body }
void sort_by_price(std::vector<Item>& items)
{
    std::sort(items.begin(), items.end(),
              [](const Item& a, const Item& b) { return ____; });
}

// Entry is NOT from a library: it's our own struct. Usage: one phone-book line.
struct Entry
{
    std::string name;
    int number = 0;
};

// std::sort compares with <, std::unique_copy with ==, so Entry needs both
bool operator<(const Entry& a, const Entry& b) { return a.name < b.name; }
bool operator==(const Entry& a, const Entry& b) { return a.name == b.name; }

// std::list comes from <list>. Usage: a linked list; cheap to insert or remove anywhere, no indexing.
// std::unique_copy comes from <algorithm>. Usage: copies a range, skipping repeats sitting side by side.
// std::back_inserter comes from <iterator>. Usage: makes the copy add to the end of lst, so lst grows.
// (yours) Function f, returns nothing, taking argument vec, which is a vector of Entries,
// passed by reference, and lst, a list of entries passed by reference.
void f(std::vector<Entry>& vec, std::list<Entry>& lst)
{
    std::sort(vec.begin(), vec.end());
    std::unique_copy(vec.begin(), vec.end(), ____);
}


// --- 11. OPTIONAL ------------------------------------------------------------
// std::optional and std::nullopt come from <optional>. Usage: a value, or "nothing".
// std::find_if comes from <algorithm>. Usage: first element passing a test, or end() if none.
std::optional<Item> find(const std::vector<Item>& items, const std::string& name)
{
    // Q: What does [&name] do?
    // A:
    auto it = std::find_if(items.begin(), items.end(),
                           [&name](const Item& i) { return i.name == name; });
    if (it == ____) return std::nullopt;
    return *it;
}


// --- 12. FILES ---------------------------------------------------------------
// <fstream> gives std::ofstream (write a file) and std::ifstream (read a file).
// Usage: open by path, then use << or >> exactly like std::cout.
bool save(const std::vector<Item>& items, const std::string& path)
{
    ____ file(path);
    // Q: What does !file test?
    // A:
    if (!file) return false;
    for (const auto& i : items)
        file << i.name << ' ' << i.price << ' ' << i.count << '\n';
    return true;
}                                          // file closes itself here: its destructor runs

std::vector<Item> load(const std::string& path)
{
    std::vector<Item> items;
    ____ file(path);
    Item i;
    // Q: Why does this loop stop at the end of the file?
    // A:
    while (file >> i.name >> i.price >> i.count)
        items.push_back(i);
    return items;
}


// --- 13. DESTRUCTORS AND OWNERSHIP -------------------------------------------
// Constructor runs when the object is made. Destructor (~Name) runs when it goes out of scope.
// std::move comes from <utility>. Usage: hands contents over instead of copying them.
struct Enemy
{
    std::string name;
    int hp;

    Enemy(std::string n, int h) : name(std::move(n)), hp(h) { std::cout << name << " spawned\n"; }
    ____ { std::cout << name << " cleaned up\n"; }
};

// std::unique_ptr and std::make_unique come from <memory>.
// Usage: a pointer that owns its object and deletes it when the pointer goes out of scope.
// It can't be copied, only moved (see main).


// --- 14. INHERITANCE AND VIRTUAL ---------------------------------------------
// Logger is a base class. = 0 means it has no write of its own: every child must supply one.
class Logger
{
public:
    virtual void write(const std::string& msg) = 0;
    virtual ~Logger() = default;           // destroying through a Logger& still runs the child's destructor
};

// : public Logger = ConsoleLogger inherits from Logger
class ConsoleLogger : public Logger
{
public:
    explicit ConsoleLogger(std::string prefix) : prefix_(std::move(prefix)) {}
    void write(const std::string& msg) ____ { std::cout << prefix_ << msg << "\n"; }

private:
    std::string prefix_;
};

// Q: l is a Logger&, but it's handed a ConsoleLogger. Which write runs, and why?
// A:
void announce(Logger& l, const std::string& msg)
{
    l.write(msg);
}


// --- 15. NAMESPACES ----------------------------------------------------------
// :: means "inside". game::util::clamp = clamp, inside util, inside game.
namespace game::util
{
    int clamp(int v, int lo, int hi)
    {
        if (v < lo) return lo;
        if (v > hi) return hi;
        return v;
    }
}


// --- 16. TEMPLATES -----------------------------------------------------------
// template <typename T>: written once, works for any type T.
// The compiler makes one real copy for each type you use it with.
template <____ T>
T biggest(const std::vector<T>& v)
{
    T best = v[0];
    for (const auto& x : v)
        if (best < x) best = x;
    return best;
}

// std::size_t comes from <cstddef>. Usage: the unsigned type for sizes and indexes.
template <typename T>
class Pool
{
public:
    void add(const T& thing) { things_.push_back(thing); }
    std::size_t size() const { return things_.size(); }

private:
    std::vector<T> things_;
};


// --- MAIN: uses every section in order ----------------------------------------
int main()
{
    // 2
    int hp = 50;
    heal(hp, 10);
    heal_if_alive(&hp, 5);
    heal_if_alive(nullptr, 5);             // safely does nothing
    std::cout << "hp: " << hp << "\n";

    // 3, 4
    std::uint8_t flags = 0;
    flags |= FLAG_SELLABLE;
    flags |= FLAG_STACKS;
    flags &= ~FLAG_STACKS;
    std::cout << "sellable: " << has(flags, FLAG_SELLABLE)
              << ", stacks: " << has(flags, FLAG_STACKS) << "\n";
    std::cout << rarity_name(Rarity::Rare) << " = " << rarity_number(Rarity::Rare) << "\n";

    // 5, 6, 8
    Bag bag(3);
    bag.add({"Sword", 100, 1, Rarity::Rare, FLAG_SELLABLE});
    bag.add({"Arrow", 1, 40, Rarity::Common, FLAG_SELLABLE | FLAG_STACKS});
    bag.add({"Triforce", 0, 1, Rarity::Legendary, FLAG_QUEST});
    bool added = bag.add({"Rock"});
    std::cout << "rock added: " << added << ", free slots: " << bag.free_slots() << "\n";
    std::cout << "bag value: " << total_value(bag.items()) << "\n";
    std::cout << "Triforce sellable: " << bag.items()[2].can_sell() << "\n";

    // 7
    Vec2 v{1.5f, 2};
    std::cout << v * 2 << ", equal: " << (v * 2 == Vec2{3, 4}) << "\n";

    // 9
    for (____ : count_by_rarity(bag.items()))
        std::cout << name << ": " << n << "\n";

    // 10
    std::vector<Item> items = bag.items();
    sort_by_price(items);
    for (const auto& i : items)
        std::cout << i.name << " ";
    std::cout << "\n";

    std::vector<Entry> phone = {{"Zelda", 3}, {"Link", 1}, {"Zelda", 3}, {"Navi", 2}};
    std::list<Entry> book;
    f(phone, book);
    for (const auto& e : book)
        std::cout << e.name << " ";
    std::cout << "\n";

    // 11
    if (auto found = find(items, "Sword"))
        std::cout << "found " << ____ << "\n";
    if (!find(items, "Deku_Nut"))
        std::cout << "no Deku_Nut\n";

    // 12
    save(items, "bag.txt");
    std::cout << "loaded " << load("bag.txt").size() << " items\n";

    // 13
    {
        auto boss = std::make_unique<Enemy>("Ganon", 999);
        std::unique_ptr<Enemy> keeper = ____;   // hand ownership over
        if (boss == nullptr)
            std::cout << "boss is now empty\n";
        std::cout << keeper->name << " has " << keeper->hp << " hp\n";
    }                                      // keeper goes out of scope here

    // 14
    ConsoleLogger log("[game] ");
    announce(log, "level complete");

    // 15
    std::cout << "clamped: " << ____(150, 0, 100) << "\n";

    // 16
    std::cout << biggest(std::vector<int>{3, 9, 4}) << " "
              << biggest(std::vector<std::string>{"Link", "Zelda", "Ganon"}) << "\n";
    ____ pool;
    pool.add(items[0]);
    std::cout << "pool size: " << pool.size() << "\n";
}

// --- EXPECTED OUTPUT ----------------------------------------------------------
// hp: 65
// sellable: 1, stacks: 0
// Rare = 1
// rock added: 0, free slots: 0
// bag value: 140
// Triforce sellable: 0
// (3, 4), equal: 1
// Common: 1
// Legendary: 1
// Rare: 1
// Triforce Arrow Sword
// Link Navi Zelda
// found Sword
// no Deku_Nut
// loaded 3 items
// Ganon spawned
// boss is now empty
// Ganon has 999 hp
// Ganon cleaned up
// [game] level complete
// clamped: 100
// 9 Zelda
// pool size: 1
