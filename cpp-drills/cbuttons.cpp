// ============================================================
//  C-BUTTON ITEM SYSTEM — modelled on Ocarina of Time's
//  "assign an item to C-Left / C-Down / C-Right" menu.
//
//  Build and run (Mac Terminal):
//      clang++ -std=c++17 cbuttons.cpp -o cbuttons
//      ./cbuttons
// ============================================================

#include <array>    // std::array  — a fixed-size array that knows its own length
#include <memory>   // std::unique_ptr — a pointer that deletes its object automatically
#include <vector>   // std::vector — an array that can grow
#include <cstdio>   // std::printf — print text (same as C's printf)

// ------------------------------------------------------------
// 1. THE BASE ITEM
//    Every item in the game shares this shape.
// ------------------------------------------------------------
class Item                                   // "class" = a struct that can also hold functions
{
public:                                      // everything below "public:" can be used from outside

    // CONSTRUCTOR: runs automatically when an Item is created.
    // ": Name(InName)" is the setup list — it fills in Name before the body runs.
    explicit Item(const char* InName) : Name(InName) {}

    // DESTRUCTOR: runs automatically when an Item is deleted.
    // "virtual" makes sure the CHILD's destructor runs too (Hookshot, Bow...).
    virtual ~Item() = default;               // "= default" = "do the normal thing"

    // "= 0" makes this a PURE VIRTUAL function: Item itself has no Use().
    // Every child class MUST write its own. You can't create a plain "Item".
    virtual void Use() = 0;

    // A getter. The "const" at the end promises: calling this changes nothing.
    const char* GetName() const { return Name; }

private:                                     // below here: only Item's own code can touch it
    const char* Name;                        // pointer to text, e.g. "Hookshot"
};

// ------------------------------------------------------------
// 2. TWO REAL ITEMS — each one "is an" Item (inheritance)
// ------------------------------------------------------------
class Hookshot : public Item                 // ": public Item" = Hookshot inherits from Item
{
public:
    Hookshot() : Item("Hookshot") {}         // pass the name up to Item's constructor

    void Use() override                      // "override" = I'm replacing Item's Use()
    {                                        // (the compiler errors if Item had no such function)
        std::printf("Hookshot: chain fires!\n");
    }
};

class Bow : public Item
{
public:
    Bow() : Item("Fairy Bow"), Arrows(30) {} // name goes to Item; Arrows starts at 30

    void Use() override
    {
        if (Arrows > 0)
        {
            --Arrows;                        // subtract one (same as Arrows = Arrows - 1)
            std::printf("Bow: arrow fired, %d left\n", Arrows);
        }
        else
        {
            std::printf("Bow: no arrows!\n");
        }
    }

private:
    int Arrows;                              // only the Bow has arrows, so it lives here
};

// ------------------------------------------------------------
// 3. THE PLAYER — owns the inventory, and has three C-buttons
// ------------------------------------------------------------
constexpr int NumCButtons = 3;               // "constexpr" = fixed at compile time

enum CButton { CLeft = 0, CDown = 1, CRight = 2 };   // names for slots 0, 1, 2

class Player
{
public:

    // Put a new item into the inventory.
    // std::unique_ptr<Item> = "I OWN this Item; delete it when I'm gone."
    // std::move hands ownership over instead of copying it.
    void GiveItem(std::unique_ptr<Item> NewItem)
    {
        Inventory.push_back(std::move(NewItem));
    }

    // The menu action: put inventory item number "Index" onto "Button".
    void AssignToC(CButton Button, int Index)
    {
        // Guard: reject an index outside the inventory.
        if (Index < 0 || Index >= static_cast<int>(Inventory.size()))
        {
            return;                          // leave the function, do nothing
        }

        // .get() gives a plain pointer to the item WITHOUT taking ownership.
        // The inventory still owns it; the C-button just points at it.
        Item* Picked = Inventory[Index].get();

        // SWAP RULE: if this item already sits on another C-button,
        // that button receives whatever was on the target button.
        for (int i = 0; i < NumCButtons; ++i)    // loop i = 0, 1, 2
        {
            if (i != Button && CSlots[i] == Picked)   // same address = same item
            {
                CSlots[i] = CSlots[Button];  // could be nullptr — that's fine, it's now empty
                break;                       // stop looping, we found it
            }
        }

        CSlots[Button] = Picked;             // re-point the target button
    }

    // Pressing a C-button during gameplay.
    void PressC(CButton Button)
    {
        Item* Equipped = CSlots[Button];     // read the pointer in that slot

        if (Equipped == nullptr)             // empty button: no crash, just nothing
        {
            std::printf("Nothing equipped.\n");
            return;
        }

        Equipped->Use();                     // "->" because Equipped is a pointer.
                                             // Calls Hookshot::Use or Bow::Use automatically
                                             // — that's what "virtual" buys you.
    }

    // Draw the three button labels.
    void PrintButtons() const
    {
        const char* Names[NumCButtons] = { "C-Left", "C-Down", "C-Right" };

        for (int i = 0; i < NumCButtons; ++i)
        {
            // TERNARY: if CSlots[i] isn't null, use its name; otherwise "Empty".
            const char* Label = CSlots[i] ? CSlots[i]->GetName() : "Empty";
            std::printf("%s: %s\n", Names[i], Label);
        }
    }

private:
    std::vector<std::unique_ptr<Item>> Inventory;    // OWNS every item
    std::array<Item*, NumCButtons> CSlots{};         // POINTS at items; {} starts all as nullptr
};

// ------------------------------------------------------------
// 4. RUN IT
// ------------------------------------------------------------
int main()
{
    Player Link;                                     // created here; destroyed at the closing }

    Link.GiveItem(std::make_unique<Hookshot>());     // inventory slot 0
    Link.GiveItem(std::make_unique<Bow>());          // inventory slot 1

    Link.AssignToC(CLeft,  0);                       // Hookshot -> C-Left
    Link.AssignToC(CRight, 1);                       // Bow      -> C-Right

    Link.PressC(CLeft);                              // "Hookshot: chain fires!"
    Link.PressC(CRight);                             // "Bow: arrow fired, 29 left"
    Link.PressC(CDown);                              // "Nothing equipped."

    Link.AssignToC(CRight, 0);                       // Hookshot onto C-Right:
                                                     // it was on C-Left, so the Bow swaps to C-Left
    Link.PrintButtons();                             // C-Left: Fairy Bow
                                                     // C-Down: Empty
                                                     // C-Right: Hookshot
    return 0;
}   // Link is destroyed here -> Inventory destroyed -> every unique_ptr deletes its Item.
    // No free(), no garbage collector. Destructors did it all.
