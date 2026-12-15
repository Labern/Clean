// ============================================================================
//  INVENTORY DRILL: read it, then write it
//
//  How it works:
//    ____      a blank: write the missing code there
//    // Q:     a reading question: write your answer on the // A: line below
//    [NEW]     something we haven't covered yet. Work it out from context,
//              or look it up.
//
//  When every blank is filled, it compiles and prints the EXPECTED OUTPUT
//  at the bottom of the file.
//  Build:  make inventory_drill && ./inventory_drill
//          (it needs C++20: add  CXXFLAGS="-std=c++20"  if it complains)
// ============================================================================

#include <iostream>
#include <fstream>
#include <string>
#include <vector>
#include <map>          // [NEW]
#include <tuple>
#include <optional>     // [NEW]
#include <memory>       // [NEW]
#include <algorithm>
#include <cstdint>

// Q: What is the difference between this and  #define MaxBagSlots 8 ?
// A:
constexpr int MaxBagSlots = 8;

// Bit flags, like OoT's. Each one is a single bit.
// Q: Write each value in binary (8 bits).
// A: FLAG_QUEST =            FLAG_SELLABLE =            FLAG_STACKS =
constexpr std::uint8_t FLAG_QUEST    = 0x01;
constexpr std::uint8_t FLAG_SELLABLE = 0x02;
constexpr std::uint8_t FLAG_STACKS   = ____;   // the next bit up

// Q: Why  enum class  rather than plain  enum ?
// A:
enum class Rarity { Common, Rare, Legendary };


// ---------------------------------------------------------------------------
// 1. STRUCT WITH DEFAULT MEMBER VALUES
// ---------------------------------------------------------------------------
struct Item
{
    std::string name;
    int price = 0;
    int count = ____;                  // a new Item starts with one of itself
    Rarity rarity = Rarity::____;      // default to the lowest rarity
    std::uint8_t flags = 0;

    // Q: What does the  const  after the brackets promise?
    // A:
    // WRITE: return true if this item has the given flag set.
    //        One expression, using the bitwise AND operator.
    bool is(std::uint8_t flag) const { return ____; }
};


// ---------------------------------------------------------------------------
// 2. OPERATOR OVERLOADING
// ---------------------------------------------------------------------------
struct Vec2
{
    float x = 0, y = 0;

    // Q: Why is the parameter  const Vec2&  and not just  Vec2 ?
    // A:
    Vec2 operator+(const Vec2& o) const { return {x + o.x, y + o.y}; }

    // WRITE: multiply both x and y by s
    Vec2 operator*(float s) const { return ____; }

    // WRITE: two Vec2s are equal when both x and y match
    bool operator==(const Vec2& o) const { return ____; }
};

// Q: This lets you write  std::cout << myVec2 . Why does it return  out ?
//    (Hint: what makes  std::cout << a << b << c  work?)
// A:
std::ostream& operator<<(std::ostream& out, const Vec2& v)
{
    return out << "(" << v.x << ", " << v.y << ")";
}


// ---------------------------------------------------------------------------
// 3. A CLASS THAT OWNS A VECTOR
// ---------------------------------------------------------------------------
class Bag
{
public:
    // Q: Explain the three parts:  explicit,  int slots = MaxBagSlots,
    //    and  : capacity_(slots)
    // A:
    // Q: Why call reserve() here?
    // A:
    explicit Bag(int slots = MaxBagSlots) : capacity_(slots) { items_.reserve(slots); }

    bool add(const Item& item)
    {
        // Stackable items join an existing stack instead of taking a new slot.
        if (item.is(FLAG_STACKS))
        {
            // WRITE: a range-for that lets you CHANGE the items inside items_
            for (____ existing : items_)
            {
                if (existing.name == item.name)
                {
                    existing.count += item.count;
                    return true;
                }
            }
        }

        // Q: Why the static_cast? (Hint: what type does size() return?)
        // A:
        if (static_cast<int>(items_.size()) >= capacity_) return false;

        // WRITE: add the item to the end of the vector
        ____;
        return true;
    }

    // [NEW] std::optional<Item> means "maybe an Item, maybe nothing".
    std::optional<Item> find(const std::string& name) const
    {
        // [NEW] std::find_if walks the range and returns an iterator to the
        //       first element that makes the lambda return true.
        // Q: What does  [&name]  mean at the start of the lambda?
        // A:
        auto it = std::find_if(items_.begin(), items_.end(),
                               [&name](const Item& i) { return i.name == name; });

        // WRITE: the iterator that find_if returns when nothing matched
        if (it == ____) return std::nullopt;

        // Q: it is an iterator. What does  *it  give you?
        // A:
        return *it;
    }

    // Returns two numbers at once.
    std::tuple<int, int> totals() const
    {
        int count = 0, value = 0;
        // WRITE: read-only loop by reference, using auto
        for (____ i : items_)
        {
            count += i.count;
            value += i.price * i.count;
        }
        return {count, value};
    }

    void sort_by_price()
    {
        // Q: The lambda answers "should a come before b?". Does this sort
        //    cheapest first or most expensive first?
        // A:
        std::sort(items_.begin(), items_.end(),
                  [](const Item& a, const Item& b) { return a.price > b.price; });
    }

    // Removes everything sellable, except quest items. Returns how many went.
    int remove_sellable()
    {
        auto before = items_.size();
        // WRITE: the condition. Sellable AND NOT a quest item.
        std::erase_if(items_, [](const Item& i) { return ____; });
        return static_cast<int>(before - items_.size());
    }

    // Q: Why does this return  const Item&  instead of  Item ?
    // A:
    const Item& operator[](std::size_t i) const { return items_[i]; }

    std::size_t size() const { return items_.size(); }

    // WRITE: how many slots are still free (capacity minus slots used)
    int free_slots() const { return ____; }

private:
    // Q: Why are these private? What would go wrong if anyone could edit them?
    // A:
    std::vector<Item> items_;
    int capacity_;
};


// ---------------------------------------------------------------------------
// 4. std::map   [NEW]  key -> value lookup, kept sorted by key
// ---------------------------------------------------------------------------
std::map<std::string, int> count_by_rarity(const std::vector<Item>& items)
{
    std::map<std::string, int> result;
    for (const auto& i : items)
    {
        // Q: result["rare"]++  works even if "rare" isn't in the map yet.
        //    What must happen behind the scenes for that to work?
        // A:
        switch (i.rarity)
        {
            case Rarity::Common:    result["common"]++;    break;
            case Rarity::Rare:      result["rare"]++;      break;
            // WRITE: the Legendary case
            ____
        }
    }
    return result;
}


// ---------------------------------------------------------------------------
// 5. FILES: save and load
// ---------------------------------------------------------------------------
bool save(const std::vector<Item>& items, const std::string& path)
{
    // WRITE: the type for an OUTPUT file stream
    ____ file(path);

    // Q: A stream can be used in an if. What does  !file  test?
    // A:
    if (!file) return false;

    for (const auto& i : items)
        file << i.name << ' ' << i.price << ' ' << i.count << '\n';
    return true;
}

std::vector<Item> load(const std::string& path)
{
    std::vector<Item> items;
    // WRITE: the type for an INPUT file stream
    ____ file(path);
    Item i;

    // Q: >> reads one word or number at a time. Why does this loop stop
    //    at the end of the file?
    // A:
    while (file >> i.name >> i.price >> i.count)
        items.push_back(i);
    return items;
}


// ---------------------------------------------------------------------------
// 6. OWNERSHIP: std::unique_ptr   [NEW]
//    A pointer that deletes what it points to automatically.
//    Only one unique_ptr can own a thing at a time.
// ---------------------------------------------------------------------------
struct Enemy
{
    std::string name;
    int hp;

    // [NEW] std::move: hand the string's memory over instead of copying it.
    Enemy(std::string n, int h) : name(std::move(n)), hp(h) {}

    // [NEW] ~Enemy() is the destructor. It runs automatically when the
    //       object is destroyed.
    ~Enemy() { std::cout << name << " cleaned up\n"; }
};


// ===========================================================================
int main()
{
    Bag bag;

    // Q: These use braces to build an Item in place. Which member does
    //    each value go into, in order?
    // A:
    bag.add({"Hookshot", 120, 1, Rarity::Rare, FLAG_QUEST});
    bag.add({"Arrow", 1, 30, Rarity::Common, FLAG_STACKS | FLAG_SELLABLE});
    bag.add({"Arrow", 1, 10, Rarity::Common, FLAG_STACKS | FLAG_SELLABLE});
    bag.add({"Biggoron_Sword", 200, 1, Rarity::Legendary, FLAG_SELLABLE});
    // WRITE: add 5 Deku_Nut, price 5, Common, sellable only
    bag.add(____);

    // Q: The second Arrow add doesn't take a slot. Why not?
    // A:
    std::cout << "slots used " << bag.size() << ", free " << bag.free_slots() << "\n";

    // Q: Two things happen in this if: a variable is declared, then tested.
    //    What does the test check?
    // A:
    // Q: Why  ->  and not  .  in  found->count ?
    // A:
    if (auto found = bag.find("Arrow"))
        std::cout << "arrows: " << found->count << "\n";

    // WRITE: unpack totals() into two variables, count and value
    ____ = bag.totals();
    std::cout << count << " items worth " << value << "\n";

    bag.sort_by_price();
    // WRITE: the loop condition. Use the right type for i.
    for (std::size_t i = 0; ____; i++)
        std::cout << i << ": " << bag[i].name << " " << bag[i].price << "\n";

    std::vector<Item> all;
    for (std::size_t i = 0; i < bag.size(); i++) all.push_back(bag[i]);

    // Q: Each element of a map is a key and a value. What are rarity and n here?
    // A:
    for (const auto& [rarity, n] : count_by_rarity(all))
        std::cout << rarity << " x" << n << "\n";

    save(all, "save.txt");
    auto loaded = load("save.txt");
    std::cout << "loaded " << loaded.size() << "\n";

    std::cout << "removed " << bag.remove_sellable() << "\n";

    // ---- Vec2 maths ----
    Vec2 pos{1, 2};
    Vec2 vel{0.5f, 0};
    // Q: Which operator functions run here, and in what order?
    // A:
    pos = pos + vel * 2.0f;
    std::cout << pos << (pos == Vec2{2, 2} ? " arrived\n" : " moving\n");

    // ---- Ownership ----
    // Q: Why is this block wrapped in its own  { }  ?
    // A:
    {
        // [NEW] std::make_unique builds the Enemy and hands you its owner.
        auto boss = std::make_unique<Enemy>("Ganon", 999);
        std::vector<std::unique_ptr<Enemy>> wave;
        wave.push_back(std::make_unique<Enemy>("Stalfos", 40));

        // WRITE: move boss into the vector. A unique_ptr can't be copied.
        wave.push_back(____);

        // Q: After the move, what does boss hold?
        // A:
        std::cout << "wave size " << wave.size() << ", boss moved: " << (boss == nullptr) << "\n";
    }
    // Q: The two "cleaned up" lines print before "done". Why?
    // A:
    std::cout << "done\n";
}

/* ===========================================================================
   EXPECTED OUTPUT
   ---------------------------------------------------------------------------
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
   =========================================================================== */
