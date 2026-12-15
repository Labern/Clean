// C++ DRILL   ____ = write code   // Q: = answer on // A:   HOW = new idea
// Your answers so far are marked (yours). Start at the enum class question.
// Build: make cpp_drill && ./cpp_drill  (C++20). Expected output at the bottom.

#include <algorithm>  // std::sort, std::unique_copy: ready-made operations on ranges
#include <cstddef>    // std::size_t: the type for sizes and indexes
#include <cstdint>    // std::uint8_t: integers of exact size (8 bits for the flags)
#include <fstream>    // std::ofstream / std::ifstream: write and read files
#include <iostream>   // std::cout: print to the screen
#include <iterator>   // std::back_inserter: lets an algorithm add to the end of a container
#include <list>       // std::list: linked list; cheap to insert or remove anywhere
#include <map>        // std::map: sorted key -> value pairs
#include <memory>     // std::unique_ptr, std::make_unique: a pointer that owns and frees its object
#include <optional>   // std::optional: a value that may or may not be there
#include <string>     // std::string: text
#include <tuple>      // std::tuple: a fixed group of mixed values
#include <utility>    // std::move: hand over contents instead of copying
#include <vector>     // std::vector: growable array; the default container

// Q: The difference between this and  #define MaxBagSlots 8 ?
// A: (yours) Adds int type; can't change, known at compile time.
//    Fix: #define is compile-time too. The real extra difference: constexpr respects scope.
constexpr int MaxBagSlots = 8;

// HOW: one bit = one yes/no. QUEST: never sold. SELLABLE: shop buys it.
//      STACKS: copies share one slot (Arrow x40 = one slot). 8 bits: 5 = 0000 0101.
// A: (yours) 0000 0001, 0000 0010, 0000 0100  (fixed: 0011 is two flags at once)
// Here we don't care about the numerical value, but rather which bit is in play:
// 0000 0001 and 0000 0000 play with the last bit, which is either on or off.
// This allows for incredibly memory efficient ways of testing logic.
// std::uint8_t comes from <cstdint>. Usage: a whole number exactly 8 bits wide (0-255), one bit per flag.
constexpr std::uint8_t FLAG_QUEST    = 0x01;
constexpr std::uint8_t FLAG_SELLABLE = 0x02;
constexpr std::uint8_t FLAG_STACKS   = 0x04;

// HOW: enum class names need Rarity:: and never turn into int by themselves.
// Q: Why enum class rather than plain enum?
// A:
enum class Rarity { Common, Rare, Legendary };

// Entry is NOT from a library: it's our own struct, defined right here.
// Usage: one phone-book line, a name and a number.
// std::string comes from <string>. Usage: text that grows as needed.
struct Entry
{
    std::string name;
    int number = 0;
};

// sort needs <, unique_copy needs == : both compare by name
bool operator<(const Entry& a, const Entry& b) { return a.name < b.name; }
bool operator==(const Entry& a, const Entry& b) { return a.name == b.name; }

// std::vector comes from <vector>. Usage: a growable array; elements sit side by side, fast to index.
// std::list comes from <list>. Usage: a linked list; cheap to insert or remove anywhere, no indexing.
// Function f, returns nothing,
// taking argument vec, which is a vector of Entries, passed by reference, and
// list, a life of entries passed by reference.
void f(std::vector<Entry>& vec, std::list<Entry>& lst)
{
    // std::sort comes from <algorithm>. Usage: sorts a range in place, using < on the elements.
    std::sort(vec.begin(), vec.end());
    // std::unique_copy comes from <algorithm>. Usage: copies a range, skipping repeats that sit next to each other.
    // std::back_inserter comes from <iterator>. Usage: makes the copy add to the end of lst, so lst grows.
    std::unique_copy(vec.begin(), vec.end(), std::back_inserter(lst));
}

// function f takes two arguments: vec, a by-reference vector of Entries -- [Entry, Entry, Entry]
// and list, a by-reference list of entries -- std::list

// sort()


// --- 1. STRUCT ---------------------------------------------------------------
struct Item
{
    std::string name;
    int price = 0;
    int count = ____;                  // a new Item is one of itself
    Rarity rarity = Rarity::____;      // the lowest rarity
    std::uint8_t flags = 0;

    // HOW: flags & flag is non-zero if that bit is on.
    // Q: What does the const after is(...) promise?
    // A:
    bool is(std::uint8_t flag) const { return ____; }
};


// --- 2. OPERATOR OVERLOADING (a + b calls a.operator+(b)) ---------------------
struct Vec2
{
    float x = 0, y = 0;

    // Q: Why const Vec2& rather than plain Vec2?
    // A:
    Vec2 operator+(const Vec2& o) const { return {x + o.x, y + o.y}; }
    Vec2 operator*(float s) const { return ____; }                 // scale x and y
    bool operator==(const Vec2& o) const { return ____; }          // x and y match
};

// Q: Why return out? (think: cout << a << b)
// A:
// std::ostream comes from <iostream>. Usage: the type of any output stream, e.g. std::cout or a file.
std::ostream& operator<<(std::ostream& out, const Vec2& v)
{
    return out << "(" << v.x << ", " << v.y << ")";
}


// --- 3. CLASS ----------------------------------------------------------------
class Bag
{
public:
    // HOW: [NEW] explicit: an int can't silently become a Bag.
    // Q: Say this line in English.
    // A:
    explicit Bag(int slots = MaxBagSlots) : capacity_(slots) { items_.reserve(slots); }

    bool add(const Item& item)
    {
        if (item.is(FLAG_STACKS))
        {
            for (____ existing : items_)                           // must change it
            {
                if (existing.name == item.name)
                {
                    existing.count += item.count;
                    return true;
                }
            }
        }
        // Q: Why the static_cast?
        // A:
        if (static_cast<int>(items_.size()) >= capacity_) return false;
        ____;                                                      // add item to the end
        return true;
    }

    // std::optional and std::nullopt come from <optional>. Usage: return a value or "nothing" instead of a null pointer.
    // HOW: [NEW] optional = an Item or nothing (std::nullopt).
    //      [NEW] lambda: [capture](params){ body }. find_if gives end() if no match.
    std::optional<Item> find(const std::string& name) const
    {
        // Q: What does [&name] do?
        // A:
        // std::find_if comes from <algorithm>. Usage: finds the first element passing a test; gives end() if none.
        auto it = std::find_if(items_.begin(), items_.end(),
                               [&name](const Item& i) { return i.name == name; });
        if (it == ____) return std::nullopt;
        return *it;
    }

    // std::tuple comes from <tuple>. Usage: groups several values so a function can return them together.
    std::tuple<int, int> totals() const
    {
        int count = 0, value = 0;
        for (____ i : items_)                                      // read-only, auto
        {
            count += i.count;
            value += i.price * i.count;
        }
        return {count, value};
    }

    void sort_by_price()
    {
        // Q: The lambda answers "a before b?". Cheapest or dearest first?
        // A:
        std::sort(items_.begin(), items_.end(),
                  [](const Item& a, const Item& b) { return a.price > b.price; });
    }

    int remove_sellable()
    {
        auto before = items_.size();
        // std::erase_if comes from <vector> (C++20). Usage: removes every element that passes a test.
        std::erase_if(items_, [](const Item& i) { return ____; }); // sellable, not quest
        return static_cast<int>(before - items_.size());
    }

    // Q: Why const Item& instead of a copy?
    // A:
    // std::size_t comes from <cstddef>. Usage: the unsigned type for sizes and indexes.
    const Item& operator[](std::size_t i) const { return items_[i]; }
    std::size_t size() const { return items_.size(); }
    int free_slots() const { return ____; }

private:
    // Q: Why private?
    // A:
    std::vector<Item> items_;
    int capacity_;
};


// --- 4. MAP [NEW]: missing keys are created with 0 on first use ---------------
// std::map comes from <map>. Usage: sorted key -> value pairs; look up a value by its key.
std::map<std::string, int> count_by_rarity(const std::vector<Item>& items)
{
    std::map<std::string, int> result;
    for (const auto& i : items)
    {
        switch (i.rarity)
        {
            case Rarity::Common:    result["common"]++;    break;
            case Rarity::Rare:      result["rare"]++;      break;
            ____                                                   // Legendary
        }
    }
    return result;
}


// --- 5. FILES [NEW]: ofstream writes with <<, ifstream reads with >> ---------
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
}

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


// --- 6. OWNERSHIP [NEW]: unique_ptr deletes for you; move it, can't copy it ---
// std::move comes from <utility>. Usage: hands an object's contents over instead of copying them.
// std::cout comes from <iostream>. Usage: prints to the screen with <<.
struct Enemy
{
    std::string name;
    int hp;
    Enemy(std::string n, int h) : name(std::move(n)), hp(h) {}
    ~Enemy() { std::cout << name << " cleaned up\n"; }             // destructor
};


// ============================================================================
//  PART 2: NAMESPACES, COLONS, CLASSES, ENUMS, TEMPLATES, CONST
// ============================================================================
namespace game
{
    constexpr int MaxLevel = 99;

    namespace items
    {
        // Q: What does : std::uint8_t do? How many bytes is a Rarity?
        // A:
        enum class Rarity : std::uint8_t { Common = 1, Rare = 2, Legendary = 3 };

        struct Stats
        {
            int attack = 0;
            int defence = ____;
        };

        // Q: The one difference between struct and class?
        // A:
        class Item
        {
        public:
            Item(std::string name, int price, Rarity rarity)
                : name_(std::move(name)), price_(price), rarity_(rarity)
            {
                ++total_created;
            }

            virtual ~Item() = default;      // [NEW] virtual: derived classes can replace

            // Q: Say this line in English.
            // A:
            const std::string& name() const { return name_; }
            int price() ____ { return price_; }                    // read-only
            Rarity rarity() const { return rarity_; }

            virtual std::string describe() const
            {
                // std::to_string comes from <string>. Usage: turns a number into text.
                return name_ + " (" + std::to_string(price_) + " rupees)";
            }

            static int total_created;       // [NEW] one shared by the whole class

        protected:                          // [NEW] private, but visible to derived classes
            std::string name_;
            int price_;

        private:
            Rarity rarity_;
        };

        int ____::total_created = 0;

        // [NEW] Weapon : public Item means a Weapon IS an Item, plus more.
        class Weapon : public Item
        {
        public:
            Weapon(std::string name, int price, Rarity rarity, Stats stats)
                : Item(std::move(name), price, rarity), stats_(stats) {}

            // Q: Why Item::describe() and not describe()?
            // A:
            std::string describe() const override
            {
                return Item::describe() + ", attack " + std::to_string(stats_.attack);
            }

            ____ stats() const { return stats_; }                  // read-only reference

        private:
            Stats stats_;
        };
    }

    namespace util
    {
        // T is filled in by the call: clamp(150, 1, 99) makes T = int.
        template <typename T>
        T clamp(const T& value, const T& low, const T& high)
        {
            if (value < low)
            {
                return low;
            }
            if (value > high)
            {
                return high;
            }
            return value;
        }

        template <____ T>
        class Pool
        {
        public:
            void add(const T& thing) { things_.push_back(thing); }
            std::size_t size() const { return things_.size(); }
            const T& at(std::size_t i) const { return things_.at(i); }

            template <typename Func>
            int count_if(Func test) const
            {
                int n = 0;
                for (____ t : things_)                             // read-only, use T
                    if (test(t)) ++n;
                return n;
            }

        private:
            std::vector<T> things_;
        };
    }
}

// Q: What's the full name behind gi::Weapon?
// A:
namespace gi = game::items;

const char* rarity_name(gi::Rarity r)
{
    switch (r)
    {
        // Q: Two kinds of colon here. Name both jobs.
        // A:
        case gi::Rarity::Common:    return "common";
        case gi::Rarity::Rare:      return "rare";
        ____
    }
    return "unknown";
}


void part2()
{
    // Q: Part 1 has its own Rarity. Which one does "Rarity" mean in here, and why?
    // A:
    using game::items::Rarity;

    gi::Weapon sword{"Biggoron_Sword", 200, Rarity::Legendary, {12, 0}};
    ____ nut{"Deku_Nut", 5, Rarity::Common};

    // Q: Which describe() runs on the as_item line?
    // A:
    const gi::Item& as_item = sword;
    std::cout << as_item.describe() << "\n";
    std::cout << nut.describe() << "\n";
    std::cout << "created: " << ____ << "\n";                      // the static counter

    std::cout << rarity_name(sword.rarity()) << " = "
              << static_cast<int>(sword.rarity()) << "\n";

    // Q: What is T in each call? Why spell out <std::string>? (hint: what type is "m"?)
    // A:
    std::cout << game::util::clamp(150, 1, game::MaxLevel) << "\n";
    std::cout << game::util::clamp(-0.5, 0.0, 1.0) << "\n";
    std::cout << game::util::clamp<std::string>("m", "a", "k") << "\n";

    ____ shop;                                                     // a Pool of gi::Item
    shop.add(nut);
    shop.add(gi::Item{"Hylian_Shield", 80, Rarity::Rare});
    shop.add(gi::Item{"Bomb", 10, Rarity::Common});
    // Q: Copies don't run Item's constructor. So what's total_created now?
    // A:

    int cheap = shop.count_if([](const gi::Item& i) { return ____; });   // under 50
    std::cout << cheap << " of " << shop.size() << " under 50\n";

    // Q: Read both right to left. Why are both assignments below allowed?
    //    Write one line using fixed that would NOT compile.
    // A:
    const char* title = "Hero";
    title = "Link";
    char buffer[] = "Zelda";
    char* const fixed = buffer;
    fixed[0] = 'z';

    std::cout << title << " " << fixed << "\n";
}


int main()
{
    Bag bag;
    bag.add({"Hookshot", 120, 1, Rarity::Rare, FLAG_QUEST});
    bag.add({"Arrow", 1, 30, Rarity::Common, FLAG_STACKS | FLAG_SELLABLE});
    bag.add({"Arrow", 1, 10, Rarity::Common, FLAG_STACKS | FLAG_SELLABLE});
    bag.add({"Biggoron_Sword", 200, 1, Rarity::Legendary, FLAG_SELLABLE});
    bag.add(____);                                    // 5 Deku_Nut, price 5, Common, sellable

    // Q: Why doesn't the second Arrow take a slot?
    // A:
    std::cout << "slots used " << bag.size() << ", free " << bag.free_slots() << "\n";

    // Q: Two things happen inside this if(...). What are they?
    // A:
    if (auto found = bag.find("Arrow"))
        std::cout << "arrows: " << found->count << "\n";

    ____ = bag.totals();                                           // into count, value
    std::cout << count << " items worth " << value << "\n";

    bag.sort_by_price();
    for (std::size_t i = 0; ____; i++)
        std::cout << i << ": " << bag[i].name << " " << bag[i].price << "\n";

    std::vector<Item> all;
    for (std::size_t i = 0; i < bag.size(); i++) all.push_back(bag[i]);

    for (const auto& [rarity, n] : count_by_rarity(all))
        std::cout << rarity << " x" << n << "\n";

    save(all, "save.txt");
    auto loaded = load("save.txt");
    std::cout << "loaded " << loaded.size() << "\n";
    std::cout << "removed " << bag.remove_sellable() << "\n";

    Vec2 pos{1, 2};
    Vec2 vel{0.5f, 0};
    // Q: Which operator functions run, in order?
    // A:
    pos = pos + vel * 2.0f;
    std::cout << pos;
    if (pos == Vec2{2, 2})
    {
        std::cout << " arrived\n";
    }
    else
    {
        std::cout << " moving\n";
    }

    {
        // std::unique_ptr and std::make_unique come from <memory>.
        // Usage: a pointer that owns its object and deletes it automatically when it goes out of scope.
        auto boss = std::make_unique<Enemy>("Ganon", 999);
        std::vector<std::unique_ptr<Enemy>> wave;
        wave.push_back(std::make_unique<Enemy>("Stalfos", 40));
        wave.push_back(____);                                      // hand boss over
        // Q: What does boss hold now?
        // A:
        std::cout << "wave size " << wave.size() << ", boss moved: " << (boss == nullptr) << "\n";
    }
    // Q: Why do the "cleaned up" lines print before "done"?
    // A:
    std::cout << "done\n";

    std::cout << "\n--- part 2 ---\n";
    part2();
}

/* EXPECTED OUTPUT
slots used 4, free 4
arrows: 40
47 items worth 385
0: Biggoron_Sword 200
1: Hookshot 120
2: Deku_Nut 5
3: Arrow 1
common x2
legendary x1
rare x1
loaded 4
removed 3
(2, 2) arrived
wave size 2, boss moved: 1
Stalfos cleaned up
Ganon cleaned up
done

--- part 2 ---
Biggoron_Sword (200 rupees), attack 12
Deku_Nut (5 rupees)
created: 2
legendary = 3
99
0
k
2 of 3 under 50
Link zelda

COLON CHECKLIST (label each job):
::   enum X : type   public:   Item(...) : name_(n)   class X : public Y   case X:   for (x : v)
*/
