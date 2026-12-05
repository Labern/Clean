"""The walkthrough notes: for each file, the parts worth stopping at.

Each note is (start, end, title, text). `start` and `end` are short pieces of the
source text; the build finds the lines they are on, so the notes survive the code
being reformatted and the build fails if one no longer matches. `end` is searched
for from the start line onwards; None means the note covers one line.
"""

NOTES = {
    "CMakeLists.txt": [
        ("cmake_minimum_required(VERSION 3.24)", "project(orderbook VERSION 1.0 LANGUAGES CXX)", "The two lines every build file starts with",
         "The first says which CMake this file was written for. An older one stops at once with a clear message, "
         "which beats failing strangely fifty lines later. The second names the project. <code>CXX</code> is how "
         "build tools spell C++, because a plus sign is awkward in a name; it tells CMake to find a "
         "C++ compiler and nothing else."),
        ("set(CMAKE_CXX_STANDARD 23)", "set(CMAKE_CXX_EXTENSIONS OFF)", "Which C++",
         "These three become the flag <code>-std=c++23</code>. <code>REQUIRED</code>: if the compiler cannot do "
         "C++23, stop, rather than quietly using something older. <code>EXTENSIONS OFF</code>: standard C++ only. "
         "Left on, the flag would be <code>-std=gnu++23</code>, which also accepts one compiler family's private "
         "additions, and code that used one would not build elsewhere."),
        ("set(CMAKE_EXPORT_COMPILE_COMMANDS ON)", None, "For your editor",
         "Writes <code>compile_commands.json</code> into the build folder: the exact compiler command for every "
         "file. VS Code reads it to know your flags and where your headers are."),
        ("if(NOT CMAKE_BUILD_TYPE AND NOT CMAKE_CONFIGURATION_TYPES)", "endif()", "Fast unless told otherwise",
         "The build type is chosen when configuring: <code>-DCMAKE_BUILD_TYPE=Debug</code>. If nobody chose, this "
         "picks <code>Release</code>. The second half of the test is for tools such as Xcode, which keep every build "
         "type in one folder and choose later; for them this must be left alone."),
        ("option(ORDERBOOK_SANITIZE", None, "A switch",
         "An <code>option</code> is an on-off setting with a description and a default, set with "
         "<code>-DORDERBOOK_SANITIZE=ON</code>. It carries the project's name because every option in a build shares "
         "one list, Catch2's included, and a bare <code>SANITIZE</code> would be asking for a collision."),
        ("add_library(orderbook_warnings INTERFACE)", "-Woverloaded-virtual -Werror)", "A library made of flags",
         "<code>INTERFACE</code> means this target has no code of its own; it exists to be linked to. Anything that "
         "links it is compiled with these options. <code>-Wconversion</code> and <code>-Wsign-conversion</code> are "
         "the two that matter most in an exchange: they refuse a 64-bit amount squeezed into 32 bits, and a signed "
         "number treated as unsigned. <code>-Wshadow</code> refuses a name that hides another."),
        ("if(ORDERBOOK_SANITIZE)", "endif()", "The two checkers",
         "Both a compile option and a link option, because a checker is two things: extra instructions added to your "
         "code as it is compiled, and a library of its own that must be linked in. "
         "<code>-fno-omit-frame-pointer</code> keeps the reports readable: it lets a checker say which function "
         "called which."),
        ("add_library(orderbook_engine STATIC", "target_link_libraries(orderbook_engine PRIVATE orderbook_warnings)", "The engine, as a library",
         "<code>STATIC</code>: an archive of object files, the one you made by hand with <code>ar</code>. "
         "<code>PUBLIC include</code>: the engine is compiled with <code>-Iinclude</code>, and so is anything that "
         "links it. <code>PRIVATE orderbook_warnings</code>: the engine is compiled with the warnings, and that is "
         "its own business; it does not impose them on whoever uses it. This block starts with one source file and "
         "gains a line with each one you finish."),
        ("add_executable(orderbook src/main.cpp)", "target_link_libraries(orderbook PRIVATE orderbook_engine orderbook_warnings)", "The program",
         "One source file, the one with <code>main</code>, linked to the engine. Everything else the program needs "
         "arrives through that link: the code, and the <code>-Iinclude</code> flag."),
        ("add_executable(orderbook_bench bench/bench.cpp)", "target_link_libraries(orderbook_bench PRIVATE orderbook_engine orderbook_warnings)", "A second program",
         "The same engine with a different <code>main</code>, for timing. Two lines, because the engine is a library."),
        ("include(CTest)", "if(BUILD_TESTING)", "Tests that can be switched off",
         "<code>include(CTest)</code> turns on CMake's test runner and defines <code>BUILD_TESTING</code>, which is on "
         "unless someone says <code>-DBUILD_TESTING=OFF</code>. A person who only wants the program does not have "
         "to build, or even have, the test framework."),
        ("find_package(Catch2 3 QUIET)", "FetchContent_MakeAvailable(Catch2)", "Finding someone else's library",
         "<b>Catch2</b> is the test framework: the library that supplies <code>TEST_CASE</code>, <code>REQUIRE</code> "
         "and a <code>main</code> that runs them. <code>find_package</code> looks for an installed copy, version 3 "
         "or newer; <code>QUIET</code> means say nothing if it is not there. If it is not, <code>FetchContent</code> "
         "downloads the source at one exact, named version and builds it as part of this project."),
        ("add_executable(orderbook_tests", "add_test(NAME orderbook_tests COMMAND orderbook_tests)", "The tests",
         "A third program. <code>Catch2::Catch2WithMain</code> is Catch2 together with its ready-made "
         "<code>main</code>, which is why no test file has one. The <code>::</code> in the name marks a target that "
         "came from outside: mistype it and CMake stops when configuring, instead of the linker failing later. "
         "<code>add_test</code> tells the test runner this program is a test, so <code>ctest</code> will run it. "
         "This list starts with one test file and gains one or two with each part you finish."),
    ],
    "include/orderbook/types.h": [
        ("// #pragma once:", "#pragma once", "Once per source file",
         "<code>#pragma once</code> tells the compiler to read this file only once per source file, however many other "
         "headers include it. Without it, <code>order.h</code> and <code>command.h</code> would each paste "
         "<code>types.h</code> into the same source file, and every type would be defined twice: an error. The comment "
         "shows the older spelling, an include guard: <code>#ifndef</code> NAME, <code>#define</code> NAME, the file, "
         "<code>#endif</code>. You will meet it in most code written before about 2010, and it does the same job."),
        ("// <angle brackets>", "#include <string_view>", "Two kinds of #include",
         "<code>#include</code> pastes the named file in at this line. Angle brackets are for headers that come with the "
         "compiler or an installed library; quotes are for this project's own. <code>&lt;cstdint&gt;</code> supplies the "
         "integer types with their size in the name."),
        ("namespace orderbook", None, "One namespace for the whole engine",
         "Everything lives in <code>orderbook</code>. Outside it you write <code>orderbook::Price</code>. A namespace keeps our names "
         "from colliding with anyone else's; it costs nothing at run time."),
        ("/// A price, in pence", "using Price", "Money is whole pence",
         "People read £10.05; the engine holds 1005. A <code>double</code> cannot hold 0.10 exactly, and the error grows as you add. Integers add exactly. "
         "<code>using</code> gives the type a second name; it is still an <code>std::int64_t</code> to the compiler."),
        ("/// An amount of money", "using Amount", "Two names, one type",
         "<code>Money</code> and <code>Amount</code> are the same 64-bit integer. The names tell the reader which idea "
         "is meant. Signed on purpose: a subtraction that goes wrong shows up as a negative number, not as "
         "18,446,744,073,709,551,615."),
        ("/// Shares in a single order", "using Volume", "Sized to the job",
         "One order's quantity fits in 32 bits. A sum of many quantities might not, so totals get 64. Choosing the "
         "width per use is ordinary in C++ and unusual elsewhere."),
        ("using OrderId", "using SymbolId", "Identifiers",
         "Three ids, three widths: order ids never run out in 64 bits; four billion accounts is plenty; 65,535 stocks "
         "is more than any exchange lists. Smaller ids make smaller structs."),
        ("/// Limits that keep", "max_quantity", "Make overflow impossible, then stop worrying",
         "Signed overflow is undefined behaviour in C++: the compiler may assume it never happens. So the limits are "
         "chosen so that the largest price times the largest quantity still fits. <code>'</code> is a digit separator."),
        ("/// The most of any one asset", "max_supply", "A cap on supply",
         "Added after an attack test overflowed a balance with twelve huge deposits. If the total of an asset fits in "
         "the type, every balance and every sum of balances fits too."),
        ("struct Currency", "inline constexpr Currency currency = pound_sterling;", "The currency, in one place",
         "A small struct: the code written on the wire, and how many digits follow the point. <code>minor_units()</code> "
         "is a <code>constexpr</code> function, so the compiler can work out the 100 while compiling. Everything that "
         "turns pence into pounds asks <code>currency</code>, so adding another currency later starts here and nowhere else."),
        ("enum class Side", "};", "enum class",
         "A type with exactly two values. <code>Side::Buy</code> does not convert to a number unless you ask with "
         "<code>static_cast</code>, and <code>Buy</code> alone is not a name. <code>: std::uint8_t</code> makes it one byte."),
        ("/// Where an order stands", "Cancelled,", "What became of an order",
         "<code>submit</code> returns one of these. The names are the ones every exchange uses, so they will mean the "
         "same thing in any trading system you read."),
        ("enum class RejectReason", "};", "Every reason to say no",
         "One list, in one place. When a new reason is added here, the compiler points at every <code>switch</code> "
         "that has not been taught about it."),
    ],
    "include/orderbook/order.h": [
        ("class PriceLevel;", None, "A forward declaration",
         "This says 'a class called PriceLevel exists' without saying what is in it. That is enough to declare a "
         "pointer to one. Including the real header here would make two headers include each other."),
        ("struct Order", "Side side;", "Plain data, widest members first",
         "A struct's members are public by default. They are laid out in the order written, and the compiler pads "
         "between them to keep each one aligned; five 8-byte members, then two 4-byte, then one byte, leaves a single "
         "gap at the end."),
        ("PriceLevel* level", "Order* next", "The order is its own list node",
         "<code>prev</code> and <code>next</code> make each order a link in the queue at its price. <code>= nullptr</code> "
         "is the value they start with. These pointers do not own anything: nobody calls <code>delete</code> through them."),
        ("static_assert(sizeof", "is_trivially_copyable", "Checked every time you compile",
         "A <code>static_assert</code> is tested by the compiler, not by the running program. If someone adds a member "
         "and the struct grows, the build stops with this message."),
    ],
    "include/orderbook/price_level.h": [
        ("class PriceLevel", "public:", "A class: members are private unless you say otherwise",
         "The only difference between <code>struct</code> and <code>class</code> in C++ is the default access. The "
         "convention is what matters: a class protects a rule, a struct is just data."),
        ("PriceLevel() = default;", "operator=(const PriceLevel&) = delete;", "Deleting the copy",
         "<code>= default</code> asks for the ordinary constructor. <code>= delete</code> removes the two functions "
         "that copy an object. Now <code>PriceLevel b = a;</code> does not compile, which is exactly what we want."),
        ("void push_back", "void fill", "Three ways to change a level",
         "Each takes <code>Order&amp;</code>, a reference: the caller's own order, not a copy, and never null. "
         "<code>noexcept</code> promises the function cannot throw."),
        ("[[nodiscard]] Order* front", "volume() const", "<code>const</code> after the brackets: a promise the compiler holds you to",
         "Every member function quietly receives a pointer to the object it was called on, named <code>this</code>. "
         "In an ordinary member function its type is <code>PriceLevel*</code>. Writing <code>const</code> after the "
         "brackets changes it to <code>const PriceLevel*</code>: inside, every member is read-only. So "
         "<code>volume_</code> here can be read but not changed. Try it, and the build stops:"
         '<pre class="cpp">Volume volume() const noexcept\n{\n    volume_ = 0;     // does not compile\n    return volume_;\n}</pre>'
         "The compiler says: <i>cannot assign to non-static data member within const member function 'volume'</i>. "
         "Why it matters: a <code>const PriceLevel&amp;</code>, a level you were only allowed to look at, can call "
         "<code>volume()</code>, <code>front()</code> and <code>empty()</code>, and nothing else. Without the "
         "<code>const</code>, the book could not even ask a read-only level its size. The rule: if a member function "
         "does not change the object, mark it <code>const</code>, always. Functions written inside the class body like "
         "these are inline."),
        ("Order* head_ = nullptr;", "Volume volume_ = 0;", "The private state",
         "A trailing underscore marks a private member. Each has a starting value, so a new level is empty without "
         "any constructor code."),
    ],
    "src/price_level.cpp": [
        ("// A source file includes its own header first", "#include <cassert>", "A source file includes its own header first",
         "If the header forgot to include something it needs, this file fails to compile and you find out at once. "
         "Then standard headers."),
        ("void PriceLevel::push_back", None, "Defining a member function",
         "<code>PriceLevel::</code> says whose function this is. The declaration was in the header; the body lives "
         "here, compiled once."),
        ("assert(order.level == nullptr", None, "What must already be true",
         "An order can be in one queue at a time. If this fires, the bug is in the caller. Asserts vanish from "
         "release builds, so they cost nothing where speed matters."),
        ("order.level = this;", "order.next = nullptr;", "The new order points back",
         "<code>this</code> is a pointer to the level the function was called on. The new order's <code>prev</code> "
         "is the old tail, which is null if the queue was empty."),
        ("if (tail_ != nullptr)", "tail_ = &order;", "Joining the back of the queue",
         "If there was a tail, it now points forward to the new order; if not, the new order is also the head. "
         "<code>&amp;order</code> takes the address of the caller's order."),
        ("volume_ += order.remaining;", None, "Keeping the promise",
         "Every function that changes the queue also updates the total, so <code>volume()</code> is always right and "
         "nobody ever has to walk the queue to add it up."),
        ("if (order.prev != nullptr)", "head_ = order.next;", "Unlinking: the side nearer the front",
         "The order before this one must now skip over it. If there is no order before it, this was the head, and "
         "the head moves on."),
        ("if (order.next != nullptr)", "tail_ = order.prev;", "Unlinking: the side nearer the back",
         "The same in mirror image. Four cases in all (front, middle, back, only order) and these two "
         "<code>if</code>s cover every one."),
        ("order.level = nullptr;", "order.next = nullptr;", "Leave nothing dangling",
         "A removed order should not still appear to be in a queue. Clearing the links makes a later mistake fail an "
         "assert instead of corrupting a list."),
        ("void PriceLevel::fill", "volume_ -= quantity;", "A partial fill",
         "The order shrinks and stays exactly where it is in the queue: trading part of an order does not cost it its "
         "place in line."),
    ],
    "include/orderbook/command.h": [
        ("struct AddSymbol", "};", "A command is plain data",
         "No functions, no rules: just the fields a request carries. <code>std::string</code> owns its text; copying "
         "the struct copies the name."),
        ("struct Deposit", "};", "A value that may be absent",
         "<code>std::optional&lt;SymbolId&gt;</code> holds a symbol or nothing. Empty means cash. The type itself "
         "says 'this can be missing'."),
        ("struct NewOrder", "};", "The order as it arrives",
         "Widest members first again: 32 bytes. This is the request; <code>Order</code> is what remains of it if it "
         "rests in the book."),
        ("struct QueryBook", "std::size_t depth;", "std::size_t",
         "The unsigned type the standard library uses for sizes and counts. Use it when a number will be compared "
         "with a container's <code>size()</code>."),
        ("using Command", None, "One of six",
         "A <code>std::variant</code> holds exactly one of its alternatives and remembers which. It is a value: no "
         "heap, no base class, no virtual functions."),
    ],
    "include/orderbook/event.h": [
        ("struct OrderAccepted", "};", "Accepted",
         "The order passed every check and was given to the book. It carries the whole order so a listener needs "
         "nothing else."),
        ("struct Trade", "};", "A trade names both sides",
         "The maker was resting; the taker arrived. <code>taker_side</code> tells you who bought: if the taker "
         "bought, the maker sold."),
        ("struct OrderCancelled", "};", "Cancelled, and why",
         "<code>remaining</code> is what never traded. The reason separates a cancel the owner asked for from one "
         "the exchange imposed."),
        ("using Event", None, "One of three",
         "The same idea as <code>Command</code>. Whoever reads events must handle all three, and the compiler can "
         "check that they do."),
    ],
    "include/orderbook/order_book.h": [
        ("using Bids", "using Asks", "Same container, opposite order",
         "A <code>std::map</code> keeps its keys sorted. The third template argument is the comparison: "
         "<code>std::greater</code> puts the highest price first. So on both sides, <code>begin()</code> is the best price."),
        ("explicit OrderBook", None, "explicit",
         "Without it, C++ would let an integer turn into an <code>OrderBook</code> wherever one was expected. "
         "<code>explicit</code> forbids that silent conversion. Put it on every one-argument constructor."),
        ("OrderStatus submit", None, "Events come out through a reference",
         "<code>const NewOrder&amp;</code>: read the caller's order without copying it. "
         "<code>std::vector&lt;Event&gt;&amp;</code>: append to the caller's vector. The return value is where the order ended up."),
        ("[[nodiscard]] const Order* find", "cost_to_buy", "Questions that change nothing",
         "Both are <code>const</code>. <code>find</code> returns a pointer because the answer may be 'no such order': "
         "a pointer can be null, a reference cannot."),
        ("[[nodiscard]] const Bids& bids()", "volume() const", "Handing out a view, not a copy",
         "Returning <code>const Bids&amp;</code> lets a caller walk the whole map without copying it and without being "
         "able to change it."),
        ("struct MatchResult", "};", "A small struct to return two things",
         "A function returns one value. When it has two things to say, give them names in a struct. Declared "
         "<code>private</code>, inside the class, because nothing outside needs it."),
        ("template <typename Levels>", "MatchResult match(", "A function template",
         "<code>Levels</code> stands for a type the compiler fills in. Call it with <code>asks_</code> and it "
         "generates a version for <code>Asks</code>; with <code>bids_</code>, a second for <code>Bids</code>. One body, two functions."),
        ("Bids bids_;", "SymbolId symbol_;", "What a book is made of",
         "Two maps, a hash map that owns the orders, and three small values. Members are constructed in the order "
         "they are declared here, and destroyed in reverse."),
    ],
    "src/order_book.cpp": [
        ("namespace\n{", "} // namespace", "Private to this file",
         "A namespace with no name. <code>crosses</code> cannot be seen from any other source file. A buy crosses an "
         "ask at or below its limit; a sell crosses a bid at or above; a market order crosses anything."),
        ("OrderBook::OrderBook", "symbol_(symbol)", "The member initialiser list",
         "The part after the colon gives members their values before the body runs. Members with defaults in the "
         "header keep those."),
        ("const MatchResult matched", "match(order, bids_, events);", "A buyer meets the asks",
         "<code>condition ? a : b</code> picks one of two expressions. The two calls look alike but are different "
         "functions, generated from the one template."),
        ("if (matched.remaining == 0)", "return OrderStatus::Filled;", "Nothing left: done",
         "The common case for an aggressive order. No order object was ever created for it."),
        ("const bool may_rest", "!matched.self_trade;", "Who may wait in the book",
         "Only a good-till-cancel limit order rests. And never after a self-trade stop: resting it would leave a bid "
         "above the same owner's ask, a crossed book."),
        ("if (may_rest)", "OrderStatus::PartiallyFilled;", "Resting the remainder",
         "If nothing traded the status is <code>New</code>; if some did, <code>PartiallyFilled</code>."),
        ("CancelReason reason", "return OrderStatus::Cancelled;", "Otherwise the remainder is cancelled",
         "The event is built in place: <code>OrderCancelled{...}</code> fills the members in the order they are "
         "declared. <code>push_back</code> appends it to the caller's vector."),
        ("while (remaining > 0 && !makers.empty())", "PriceLevel& level = best->second;", "Always the best price first",
         "<code>begin()</code> is an iterator to the first entry. A map entry is a pair: <code>first</code> is the "
         "key (the price), <code>second</code> the value (the level). <code>auto</code> saves writing the iterator's long type."),
        ("if (!crosses(taker, price))", "break;", "Stop at the limit",
         "The best price is not good enough, so no worse price will be either. This one check is all a limit is."),
        ("Order& maker = *level.front();", "return {remaining, true};", "Oldest order first, unless it is your own",
         "<code>*</code> turns the pointer into a reference. <code>return {remaining, true}</code> builds the "
         "<code>MatchResult</code> from two values."),
        ("const Quantity traded", "last_price_ = price;", "The trade",
         "The smaller of what the taker wants and what the maker has. The price is the maker's. Assigning to the "
         "<code>std::optional</code> makes it hold a value."),
        ("if (traded == maker.remaining)", "level.fill(maker, traded);", "The maker is finished, or shrinks",
         "After <code>erase(maker)</code>, <code>maker</code>, and possibly <code>level</code> and <code>best</code>, "
         "refer to things that no longer exist. The loop touches none of them again: it starts over from <code>begin()</code>."),
        ("Order& resting = orders_[order.id];", "resting.side = order.side;", "Creating the resting order",
         "<code>operator[]</code> on a map creates the entry if the key is new and returns a reference to it. The "
         "order now lives inside the hash map and will not move."),
        ("bids_[order.price].push_back(resting);", "asks_[order.price].push_back(resting);", "Joining its price level",
         "<code>operator[]</code> again: the level is created if this is the first order at that price. Then the "
         "order is linked to the back of the queue."),
        ("const auto found = orders_.find(id);", "return true;", "Cancel",
         "<code>find</code> returns an iterator, or <code>end()</code> if there is no such key. Use <code>find</code> "
         "here, not <code>[]</code>, which would create an empty order."),
        ("PriceLevel& level = *order.level;", "orders_.erase(id);", "Where an order ends",
         "Unlink it, drop the level if it emptied, then erase it from the hash map, which destroys it. The id is "
         "copied first because the order it lives in is about to be destroyed."),
        ("const Order* OrderBook::find", "nullptr;", "A const lookup",
         "<code>&amp;found-&gt;second</code> is the address of the order inside the map. Returning a pointer to "
         "<code>const</code> lets callers look but not touch."),
        ("for (const auto& [price, level] : asks_)", "wanted -= taken;", "Walking the asks",
         "A range-for over a map visits entries in sorted order. <code>[price, level]</code> names the two halves of "
         "each entry. <code>static_cast</code> is an explicit, visible conversion."),
    ],
    "include/orderbook/balance.h": [
        ("class Balance", "public:", "A class with a rule",
         "Neither part may go negative. With the members private, the only code that can break the rule is the four "
         "functions below, and each one is three lines."),
        ("void deposit", "void spend", "Four operations, and no setter",
         "There is no way to simply set a balance. Money arrives, is set aside, is given back, or leaves. Anything "
         "else the exchange does with money is a combination of these."),
        ("[[nodiscard]] bool reserve", None, "An answer you must not ignore",
         "<code>[[nodiscard]]</code> makes the compiler warn if a caller throws the result away, and our build turns "
         "warnings into errors."),
        ("Amount available_ = 0;", "Amount reserved_ = 0;", "Sixteen bytes",
         "The whole object is two integers. Copying a <code>Balance</code> is as cheap as copying two numbers."),
    ],
    "src/balance.cpp": [
        ("bool Balance::reserve", "return true;", "All or nothing",
         "If there is not enough, nothing changes and the answer is false. A function that either does its whole job "
         "or leaves everything as it was is much easier to reason about."),
        ("void Balance::release", "available_ += amount;", "Giving it back",
         "The assert states what the caller owes: you cannot release more than is reserved. If it fires, the "
         "exchange's arithmetic is wrong somewhere."),
        ("void Balance::spend", "reserved_ -= amount;", "Money leaving the account",
         "Only reserved money can be spent. That is the guarantee the whole exchange rests on: nothing is paid out "
         "that was not set aside first."),
    ],
    "include/orderbook/account.h": [
        ("[[nodiscard]] Balance& cash() noexcept", "const Balance& cash() const", "The same function, twice",
         "The compiler picks by whether the account is <code>const</code>. A changeable account gives a changeable "
         "balance; a read-only account gives a read-only one. This pair is called a const overload."),
        ("[[nodiscard]] Balance& holding", None, "May grow the vector",
         "Not <code>const</code> and not <code>noexcept</code>: it can allocate. The comment above it is a real "
         "warning, and the exchange is written with it in mind."),
        ("Balance cash_;", "std::vector<Balance> holdings_;", "Composition",
         "An account has a balance and a vector of balances. The compiler writes its constructor, copy, move and "
         "destructor from those of its members."),
    ],
    "src/account.cpp": [
        ("if (symbol >= holdings_.size())", "return holdings_[symbol];", "Grow, then index",
         "<code>resize</code> adds zero balances up to the new size. <code>std::size_t{1}</code> keeps the addition "
         "in the vector's own size type, so no narrowing warning."),
    ],
    "include/orderbook/exchange.h": [
        ("struct Symbol", "};", "A listed stock",
         "A name, a tick size, its book, and how many shares exist. A struct, because the exchange is the only thing "
         "that touches it."),
        ("std::expected<SymbolId, RejectReason> add_symbol", None, "A result or a reason",
         "<code>std::expected&lt;T, E&gt;</code> holds a <code>T</code> on success or an <code>E</code> on failure. "
         "The caller cannot get at the value without first checking which."),
        ("std::expected<OrderStatus, RejectReason> submit", "std::vector<Event>& events);", "The main entry point",
         "On success you get the status and the events are appended. On rejection you get the reason and "
         "<code>events</code> is untouched."),
        ("[[nodiscard]] std::optional<SymbolId> find_symbol", "account(AccountId id) const;", "Three ways to say 'maybe'",
         "<code>std::optional</code> for a small value that might not exist; a pointer to <code>const</code> for a "
         "large object that might not exist. <code>std::string_view</code> accepts any text without copying it."),
        ("[[nodiscard]] std::expected<void, RejectReason> validate", None, "expected of void",
         "Nothing to return on success, a reason on failure. <code>private</code> and <code>const</code>: validating "
         "an order changes nothing."),
        ("std::vector<Symbol> symbols_;", "OrderId last_order_id_ = 0;", "The whole state of the exchange",
         "Everything the exchange knows is in these four members. Replay works because these, and nothing else, "
         "decide what happens next."),
    ],
    "src/exchange.cpp": [
        ("Amount reserved_for", "Amount{quantity};", "What a resting order ties up",
         "Cash for a buy (price times quantity), shares for a sell. <code>Amount{quantity}</code> converts with "
         "braces, which refuse any conversion that could lose information."),
        ("if (name.empty() || find_symbol(name).has_value())", "return std::unexpected(RejectReason::TooManySymbols);", "Refusing a listing",
         "<code>std::unexpected(reason)</code> is how a function returns the failure half of a "
         "<code>std::expected</code>. Checks first, each with its own reason, then the work. The last one is about "
         "room: a <code>SymbolId</code> is 16 bits, and its largest value is kept to mean 'no such stock'."),
        ("const auto id = static_cast<SymbolId>", "return id;", "Listing a stock",
         "<code>std::move(name)</code> hands the string's buffer to the new <code>Symbol</code> without copying the "
         "characters. Returning <code>id</code> converts to the success half automatically."),
        ("Amount& issued", "issued += deposit.amount;", "The supply cap",
         "A reference chosen by a condition: it names either the stock's counter or the cash counter. Note the "
         "comparison is arranged so that nothing is added before it is known to fit."),
        ("Account& account = accounts_[deposit.account];", "balance.deposit(deposit.amount);", "Opening an account by depositing",
         "<code>operator[]</code> creates the account if it is new. The same expression later in the file would be a "
         "bug, which is why the rest of the file uses <code>at</code>."),
        ("if (order.symbol >= symbols_.size())", "return std::unexpected(RejectReason::PriceOffTick);", "The pre-trade checks",
         "Unknown stock, unknown account, bad quantity, bad price, price off the tick. <code>%</code> is the "
         "remainder: a price is on the tick when dividing by the tick size leaves nothing over."),
        ("if (order.id <= last_order_id_)", "last_order_id_ = order.id;", "An id is used once",
         "The first thing checked, and the id is spent whether or not the order survives the other checks. That "
         "keeps one rule true for ever: an id appears in the journal at most once."),
        ("if (const auto valid = validate(order); !valid)", "return std::unexpected(valid.error());", "if with an initialiser",
         "Declare, then test, in one statement; <code>valid</code> exists only inside the <code>if</code>. An "
         "<code>expected</code> is true when it holds a value. <code>error()</code> is the reason, passed up unchanged."),
        ("Amount reserved = reserved_for", "reserved = book.cost_to_buy(order.quantity);", "The most it could cost",
         "A limit buy reserves its limit price for every share. A market buy has no price, so it reserves exactly "
         "what the asks would charge at this instant."),
        ("Balance& funds", "RejectReason::InsufficientShares);", "Can the account pay?",
         "<code>funds</code> is the cash balance for a buyer, the stock's balance for a seller. If "
         "<code>reserve</code> fails, nothing has changed and the order is refused."),
        ("const std::size_t first_event", "book.submit(order, events);", "Hand it to the book",
         "Remember where this order's events begin, since the caller's vector may already hold others. The accepted "
         "event goes in before the trades it leads to."),
        ("for (std::size_t i = first_event + 1", "reserved -= settle(*trade);", "Settle every trade",
         "<code>std::get_if&lt;Trade&gt;</code> returns a pointer to the trade if this event is one, or null. "
         "Declaring it in the <code>if</code> keeps it in scope only where it is valid."),
        ("const Order* resting = book.find(order.id);", "funds.release(reserved - still_needed);", "Give back what was not needed",
         "One rule covers every case: keep what the resting remainder needs, release the rest. That returns price "
         "improvement on a buy and everything reserved for a cancelled remainder."),
        ("const bool taker_buys", "return taker_buys ? cost : Amount{trade.quantity};", "Money one way, shares the other",
         "The buyer's cash was reserved, so it is spent; the seller's shares were reserved, so they are spent. Each "
         "receives the other into <code>available</code>. Four lines, and the totals cannot change."),
        ("if (order == nullptr || order->account != cancel.account)", "return std::unexpected(RejectReason::UnknownOrder);", "Only the owner may cancel",
         "<code>||</code> stops at the first true part, so <code>order-&gt;account</code> is never read through a "
         "null pointer. Both cases give the same answer on purpose."),
        ("const Side side = order->side;", "funds.release(reserved);", "Copy what you need before it is gone",
         "<code>book.cancel</code> destroys the order. Anything read from it must be read first. This is the kind of "
         "lifetime rule C++ leaves to you."),
        ("const auto found = std::find_if", "static_cast<SymbolId>(found - symbols_.begin());", "An algorithm and a lambda",
         "<code>std::find_if</code> walks a range and returns the first element the function accepts. The lambda "
         "<code>[name](const Symbol&amp; symbol) {...}</code> is that function; <code>[name]</code> copies "
         "<code>name</code> into it. Subtracting two iterators gives the position."),
    ],
    "include/orderbook/protocol.h": [
        ("enum class ParseError", "};", "A second kind of failure",
         "A line that is not well formed is a different thing from an order the exchange refuses, so it has its own "
         "type. No underlying type given: it is never stored in bulk."),
        ("[[nodiscard]] std::expected<Command, ParseError> parse_command", "const Exchange& exchange);", "Text in, command or error out",
         "<code>std::string_view</code> is a pointer and a length: it looks at text owned by someone else. Cheap to "
         "pass, but it must not outlive the text it looks at."),
        ("void format_event", "std::string& out);", "Appending to the caller's string",
         "Each function adds one line to <code>out</code>. Reusing one string for many lines means one allocation, "
         "not thousands."),
    ],
    "src/protocol.cpp": [
        ("struct Fields", "};", "A line cut into views",
         "<code>std::array</code> is a fixed-size array that knows its own size. Seven string views live inside the "
         "struct itself: no heap at all. <code>fields.word[0]</code> is the command, <code>fields.count</code> says "
         "how many words the line had."),
        ("Fields split", "return fields;", "Splitting without copying",
         "<code>find_first_not_of</code> and <code>find_first_of</code> return positions; <code>npos</code> means "
         "'not found'. <code>substr</code> on a view makes another view. Returning the struct by value is free: the "
         "compiler builds it directly in the caller."),
        ("template <typename T>\nstd::optional<T> parse_number", "return value;", "One parser for every integer type",
         "<code>parse_number&lt;Quantity&gt;</code> and <code>parse_number&lt;Price&gt;</code> are different "
         "functions from this one template. <code>from_chars</code> must consume the whole field and the value must "
         "fit <code>T</code>, or the answer is nothing."),
        ("std::optional<Money> parse_money", "return amount;\n}", "Pounds in, pence out, no floating point",
         "<code>10.05</code> is cut at the point into two whole numbers, 10 and 5, and becomes 10 × 100 + 5. A "
         "<code>double</code> would have made it 1004.9999. <code>10.5</code> means fifty pence, so a short fraction is "
         "scaled up. Too many digits, a missing part, or a sign, and the answer is nothing: refused, never rounded."),
        ("SymbolId symbol_id", "value_or(invalid_symbol);", "A name that matches nothing",
         "<code>value_or</code> returns what the optional holds, or the fallback. The parser does not reject an "
         "unknown stock; it marks it, and the exchange rejects it with a proper reason."),
        ("const auto id = parse_number<OrderId>", "return std::unexpected(ParseError::BadNumber);", "Three numbers, one check",
         "Each result is an optional. <code>!id</code> is true when it is empty. From here on <code>*id</code> is "
         "safe to use."),
        ('if (fields.word[5] == "MARKET")', "order.price = *price;", "A price or the word MARKET",
         "Comparing a string view with a literal compares the characters. A market order is recorded as "
         "immediate-or-cancel because it never rests."),
        ("if (fields.count == 7)", "return order;", "An optional seventh field",
         "<code>return order;</code> converts the <code>NewOrder</code> into the variant, and the variant into the "
         "success half of the expected."),
        ("const bool cash = fields.word[2] == currency.code;", "parse_number<Amount>(fields.word[3]);", "One field, two meanings",
         "After <code>GBP</code> the amount is money; after a stock it is a count of shares. The conditional operator "
         "picks which parser to call; both return an optional, so the check after it is the same."),
        ("std::string_view to_string(CancelReason reason) noexcept", 'return "?";', "A switch with no default",
         "Every enumerator has a case. Leave one out and the compiler warns. The final <code>return</code> is only "
         "reached if the value was never a valid enumerator."),
        ("void format(const Trade& trade", "to_string(trade.taker_side));", "Formatting a line",
         "<code>std::format_to</code> writes into a destination; <code>std::back_inserter(out)</code> makes that "
         "destination 'append to this string'. Each <code>{}</code> takes the next argument."),
        ("template <typename Levels>\nvoid format_levels", "++shown;", "A template again",
         "Bids and asks are different types, so printing them takes a template too. The compiler writes two versions."),
        ("const std::string_view verb = fields.word[0];", "return std::unexpected(ParseError::UnknownCommand);", "Dispatch on the first word",
         "A plain chain of comparisons. For seven commands this is as fast as anything cleverer and far easier to read."),
        ("std::string format_money(Money amount)", "currency.decimals);", "Pence back to pounds",
         "Division gives the pounds, remainder the pence. In <code>{:0{}}</code> the second pair of braces is filled "
         "in too: the width comes from the currency, so 5 pence is written <code>05</code>."),
        ("std::visit([&](const auto& held) { format(held, exchange, out); }, event);", None, "Calling the right function for what the variant holds",
         "<code>std::visit</code> calls the lambda with the alternative currently in the variant. <code>const auto&amp;</code> "
         "makes the lambda a template, and ordinary overloading picks which <code>format</code>. <code>[&amp;]</code> "
         "lets the lambda use the surrounding variables by reference."),
    ],
    "include/orderbook/journal.h": [
        ("explicit Journal", None, "A constructor that can fail",
         "A constructor has no return value, so the only way to say 'this object could not be made' is to throw. If "
         "it throws, the object never exists."),
        ("void append", "void flush();", "Write, then make sure",
         "<code>append</code> hands the line to the stream's buffer. <code>flush</code> pushes the buffer to the "
         "operating system."),
        ("std::ofstream file_;", None, "The member does the housekeeping",
         "No destructor is written, yet the file is closed when the journal is destroyed, because "
         "<code>std::ofstream</code>'s own destructor closes it."),
    ],
    "src/journal.cpp": [
        ("Journal::Journal", '"cannot open journal: " + path.string());', "Open for appending, or throw",
         "The stream is constructed in the initialiser list. <code>!file_</code> is true if it failed to open. "
         "<code>std::runtime_error</code> is the standard exception for failures discovered while running."),
        ("file_ << line << '\\n';", '"cannot write to journal");', "Check the stream after using it",
         "A stream does not throw when a write fails; it sets a flag and carries on silently. You have to ask. "
         "<code>'\\n'</code> ends the line without forcing a flush, which <code>std::endl</code> would."),
    ],
    "include/orderbook/engine.h": [
        ("void handle", None, "The whole exchange behind one function",
         "A line in, lines appended to <code>out</code>. No files, no sockets, no clock. That is why the same class "
         "runs live, in replay, in tests and in the benchmark."),
        ("std::size_t replay", None, "Any input stream",
         "<code>std::istream&amp;</code> is the base type of every input stream: a file, a string in a test, "
         "standard input. The function does not need to know which."),
        ("void attach", None, "Borrowing, not owning",
         "The engine stores the address of a journal someone else owns. The caller must keep the journal alive for "
         "as long as the engine uses it."),
        ("void apply(const AddSymbol& command", "void apply(const QueryAccount& command", "Six functions with one name",
         "Overloading: the compiler chooses by the type of the argument. <code>std::visit</code> will use that to "
         "send each command to the right one."),
        ("Exchange exchange_;", "Journal* journal_ = nullptr;", "Owned, reused, borrowed",
         "The exchange is a member: the engine owns it outright. The event vector is kept between calls so its "
         "memory is reused. The journal pointer is null until one is attached."),
    ],
    "src/engine.cpp": [
        ("bool changes_state", "QueryAccount>(command);", "Which commands to remember",
         "<code>std::holds_alternative&lt;T&gt;</code> asks a variant whether it currently holds a <code>T</code>. "
         "Queries read; everything else is journalled."),
        ("const auto command = parse_command(line, exchange_);", "return;", "Refuse what does not parse",
         "A malformed line never reaches the exchange and never reaches the journal. The error line echoes what was "
         "sent."),
        ("if (journal_ != nullptr && changes_state(*command))", "journal_->append(line);", "Write-ahead",
         "The original text is journalled, exactly as it arrived, before anything is done with it. <code>-&gt;</code> "
         "calls a member function through a pointer."),
        ("std::visit([&](const auto& held) { apply(held, out); }, *command);", None, "Dispatch",
         "The variant holds one of six command types; this calls the <code>apply</code> written for it. Adding a "
         "seventh command without an <code>apply</code> would not compile."),
        ("while (std::getline(journal, line))", "++count;", "Replay is the same code path",
         "<code>std::getline</code> reads one line and returns the stream, which is true while reading succeeds. "
         "Each line goes through <code>handle</code> exactly as a live one does; the output is thrown away."),
        ("events_.clear();\n    const auto status", "format_events(out);", "One command, start to finish",
         "<code>clear</code> empties the vector but keeps its memory. If the exchange refused, one "
         "<code>REJECTED</code> line; otherwise every event in order."),
    ],
    "include/orderbook/log.h": [
        ("enum class LogLevel", "};", "Ordered levels",
         "Enumerators count up from zero, so <code>Debug &lt; Info &lt; Warning &lt; Error</code>, and levels can be "
         "compared."),
        ("void write_log(LogLevel level, std::string_view message);", None, "The whole interface",
         "Callers build the message themselves. Two functions are all a program this size needs."),
    ],
    "src/log.cpp": [
        ("LogLevel threshold = LogLevel::Info;", None, "State private to one file",
         "A variable in an anonymous namespace: it lives for the whole program but only this file can name it."),
        ("if (level < threshold)", "return;", "Drop what nobody asked for",
         "<code>enum class</code> values of the same type compare by their position in the list."),
        ("const std::time_t now", "std::gmtime(&now));", "The time, the C way",
         "<code>std::array&lt;char, 32&gt;</code> is the buffer; <code>data()</code> gives the raw pointer the C "
         "function wants, <code>size()</code> its length, so the function cannot write past the end."),
        ("std::cerr << stamp.data()", None, "Standard error",
         "<code>std::cerr</code> is a separate stream from <code>std::cout</code> and is not buffered, so a log line "
         "appears at once and never lands in the middle of the event stream."),
    ],
    "src/main.cpp": [
        ("constexpr std::string_view green", "constexpr std::string_view normal", "Talking to the terminal",
         "A terminal does not print these characters: it obeys them. Each begins with the escape character, written "
         "<code>\\033</code>, then <code>[</code>, some numbers and an <code>m</code>. <code>1</code> is bold, "
         "<code>2</code> is dim, <code>32</code> is green, <code>0</code> undoes everything. They are named once, here, "
         "so the rest of the file says <code>green</code> and not a string of punctuation."),
        ("struct Presentation", "};", "One row of a table",
         "How one kind of event is shown to a person: its first word, its colour, and a few words saying what it means "
         "and what each field is. Three <code>std::string_view</code> members: views of text that lives in the program "
         "itself, so nothing is copied or allocated."),
        ("constexpr std::array<Presentation, 10> presentations", "}};", "A table, not ten ifs",
         "The whole policy for showing events is this table: add a kind of event and you add a row. "
         "<code>constexpr</code>, so it is built by the compiler and costs nothing when the program starts. The double "
         "braces are one pair for the <code>std::array</code> and one for the plain array inside it."),
        ("struct Options", "};", "The program's settings",
         "A plain struct with defaults. <code>std::filesystem::path</code> is the standard type for a file name."),
        ("for (int i = 1; i < argc; ++i)", "throw std::invalid_argument", "Reading the command line",
         "<code>argv[0]</code> is the program's own name, so options start at 1. Each is viewed as a "
         "<code>std::string_view</code> so it can be compared with <code>==</code>. Anything unrecognised is an error, "
         "not a guess."),
        ('extern "C" void stop_reading', "::close(STDIN_FILENO);", "A signal handler",
         "The operating system calls this when you press Ctrl-C. Inside it almost nothing is safe to call. Closing "
         "standard input is, and it makes the read loop end the ordinary way. <code>::close</code> with leading "
         "colons means the global function, not one of ours."),
        ("void show(std::string_view events)", "start = end + 1;\n    }\n}", "Showing the answer to a person",
         "The answer may hold many lines, so this walks it a line at a time. <code>find</code> gives the position of "
         "the next line end; <code>substr</code> on a view makes another view. The first word picks the row of the "
         "table with <code>std::find_if</code> and a lambda. The event is printed in its colour, then its meaning "
         "underneath, dimmed. A line whose first word is not in the table is still printed, in bold."),
        ("void send(std::string& out, bool to_terminal)", "out.clear();\n}", "Two kinds of reader",
         "A person gets colour and words. A program gets the bare events, byte for byte the wire format, because a "
         "program reading <code>ACCEPTED 1 1 PEN BUY 10 10.00</code> must not find colour codes in it. This is why "
         "<code>ls</code> shows colour on your screen and none when its output goes into a file."),
        ("if (std::ifstream saved{options.journal})", "engine.attach(*journal);", "Replay, then start journalling",
         "The file is opened in the <code>if</code>: true if it exists. Then the journal is constructed in place with "
         "<code>emplace</code> and attached. Order matters: replay first, or every replayed line would be written again."),
        ("std::signal(SIGINT, stop_reading);", "std::signal(SIGTERM, stop_reading);", "Asking to be told",
         "Ctrl-C sends <code>SIGINT</code>; <code>kill</code> sends <code>SIGTERM</code>. Both now call our handler "
         "instead of ending the program on the spot."),
        ("const bool to_terminal = ::isatty(STDOUT_FILENO) == 1;", None, "Who is reading?",
         "<code>isatty</code> asks the operating system whether a stream is a terminal. Standard output is a terminal "
         "when you run the program by hand, and a pipe when another program runs it or you send its output to a file. "
         "Asked once, before the loop."),
        ("while (std::getline(std::cin, line))", "send(out, to_terminal);\n        }\n    }", "The read loop",
         "Read a line, handle it, and when no more input is waiting, flush the journal and then write the answers. "
         "The loop ends when <code>getline</code> fails: end of input."),
        ("try\n    {", "return EXIT_FAILURE;", "One place where exceptions end",
         "Everything runs inside this <code>try</code>. Whatever is thrown anywhere below arrives here as a "
         "<code>std::exception</code>; <code>what()</code> is its message. The exit code tells whoever started us that it failed."),
        ("std::ios::sync_with_stdio(false);", "std::cin.tie(nullptr);", "Making the streams fast",
         "By default the C++ streams stay in step with C's <code>printf</code>, and <code>std::cin</code> flushes "
         "<code>std::cout</code> before every read. We use neither feature, and switching them off makes reading "
         "several times faster."),
    ],
}
