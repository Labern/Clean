"""The writing order: the build file, then 23 files of C++, each needing only the files before it.

The text here is the guide's step-by-step tour. check.py follows the same order.
"""

SESSIONS = {
    1: ("the order book",
        "Eight files. By the end you have a matching engine for one stock that knows nothing about money: "
        "orders go in, trades and cancellations come out. You can run its tests after the fourth file."),
    2: ("accounts and risk",
        "Six files. The exchange gets accounts, and every order is checked and paid for. "
        "After this, the books balance to the penny after every single event, and a test proves it."),
    3: ("the command line",
        "Nine files. The exchange becomes a program: it reads commands as text, writes events as text, "
        "remembers everything in a journal and rebuilds itself from that journal when it starts."),
}

STEPS = [
    # ---------------------------------------------------------------- session 1
    dict(session=1, file="include/orderbook/types.h", title="The vocabulary",
         why="Start here because every other file uses these names. It is all declarations: no logic, nothing to get "
             "wrong except the choices. Each integer type is picked for a reason written beside it; read the reasons, "
             "because you will be asked for them.",
         choices=[
             "<b>Type aliases</b> (<code>using Price = std::int64_t</code>), not a wrapper struct per type. An alias is free "
             "and reads well, but the compiler will happily let you add a price to a quantity. A wrapper struct stops "
             "that at the cost of writing its operators. Aliases here; the wrapper is a challenge.",
             "<b>Signed 64-bit for money</b>. Unsigned looks right for something that is never negative, but then "
             "<code>available - cost</code> wraps to an enormous number when you get it wrong. Signed turns the same bug "
             "into a negative balance you can see and assert on.",
             "<b>Unsigned 32-bit for quantity</b>. A negative quantity has no meaning, so the type cannot hold one. The "
             "parser then has nothing to check: <code>-5</code> simply fails to parse.",
             "<b><code>enum class</code> with <code>std::uint8_t</code> underneath</b>. Plain <code>enum</code> leaks its "
             "names into the surrounding scope and converts to <code>int</code> silently. The one-byte base keeps "
             "<code>Order</code> small.",
             "<b>One <code>Currency</code>, named once</b>, not <code>100</code> and <code>\"GBP\"</code> scattered through the code. "
             "Everything that turns pence into pounds asks it, so a second currency starts with one change in one place. "
             "Simplified: one currency for the whole exchange; a real one prices each stock in its own.",
             "<b><code>inline constexpr</code> for constants</b>. <code>#define</code> ignores scope and type; a plain "
             "<code>const</code> in a header gives every source file its own copy.",
         ],
         learn="type aliases, fixed-width integers, a small struct with a <code>constexpr</code> function, <code>enum class</code>, "
               "namespaces, <code>#pragma once</code>."),
    dict(session=1, file="include/orderbook/order.h", title="One resting order, 56 bytes",
         why="The smallest real thing in the system. An order in the book is a struct with its queue links built in. "
             "Write the members in this exact order and then look at the two <code>static_assert</code> lines: the "
             "compiler checks the size for you every time you build.",
         choices=[
             "<b>A struct, not a class.</b> Use a class when there is a rule the object must always obey, and private "
             "members to protect it. <code>Order</code> has no rule of its own; the rules belong to the level and the "
             "book. Making its members private would only add getters.",
             "<b>Links inside the order</b> (an intrusive list), not <code>std::list&lt;Order&gt;</code>. See step 3.",
             "<b>Members widest first.</b> The careless order costs 8 bytes per order, about 14% more memory and fewer "
             "orders per cache line. The picture in the design section shows where the padding goes.",
             "<b><code>PriceLevel* level</code></b> costs 8 bytes and buys a truly constant-time cancel: without it, "
             "cancelling means searching the map for the order's price first.",
         ],
         learn="struct layout, alignment and padding, forward declarations, raw pointers that do not own, "
               "<code>static_assert</code>."),
    dict(session=1, file="include/orderbook/price_level.h", title="The queue at one price",
         why="Your first class. It has a rule: <code>volume()</code> always equals the sum of what is left on its "
             "orders, and the orders are always in arrival order. The header says what the class promises; the next "
             "file keeps the promise.",
         choices=[
             "<b>A hand-written linked list</b>, not <code>std::list&lt;Order&gt;</code> and not "
             "<code>std::deque&lt;Order&gt;</code>. <code>std::list</code> gives the same constant-time insert and "
             "erase, and is what most people would write first; it costs a second allocation per order and the order "
             "has to remember its own iterator. A deque is fast at both ends but cannot remove from the middle "
             "without shuffling, and cancels come from the middle.",
             "<b>Copying is deleted.</b> Orders hold a pointer back to their level. A copied level would have orders "
             "that point at the original. Deleting the copy functions turns that mistake into a compile error.",
             "<b><code>noexcept</code></b> on every function: none of them can fail, and saying so lets callers and "
             "the compiler rely on it.",
             "<b><code>[[nodiscard]]</code></b> on the getters: calling <code>level.empty()</code> and ignoring the "
             "answer is always a mistake (people mean <code>clear</code>).",
         ],
         learn="class versus struct, <code>public</code>/<code>private</code>, <code>const</code> member functions, "
               "deleted functions, default member initialisers."),
    dict(session=1, file="src/price_level.cpp", title="The linked list",
         why="Three short functions, all pointer surgery. Draw four boxes on paper and follow each one before you type "
             "it. This is the first file you can run.",
         choices=[
             "<b><code>if</code>/<code>else</code> for the head and tail cases</b>, not a sentinel node. A dummy node "
             "at each end removes the branches, but it costs memory on every one of thousands of levels and is harder "
             "to read.",
             "<b><code>assert</code> for what must already be true.</b> An assert is a statement to the next "
             "programmer, checked in debug builds and compiled out of release builds. It is for bugs in our own code, "
             "never for bad input from outside.",
         ],
         learn="pointers, <code>nullptr</code>, references, <code>assert</code>, defining member functions outside the class.",
         runs="6 tests in <code>test_price_level.cpp</code> should pass."),
    dict(session=1, file="include/orderbook/command.h", title="What the outside world can ask",
         why="Six plain structs, one per thing a client can ask for, and a <code>std::variant</code> that can hold any "
             "one of them. You need <code>NewOrder</code> now for the book; the others wait for sessions 2 and 3.",
         choices=[
             "<b><code>std::variant</code></b>, not a base class with virtual functions and not a struct with a "
             "<code>type</code> field and every possible member. A variant holds exactly one alternative, knows which, "
             "and the compiler checks you handle them. Inheritance would mean allocating each command on the heap.",
             "<b><code>std::optional&lt;SymbolId&gt;</code> for the deposit's asset</b>: empty means cash. The "
             "alternative is a magic value, which every reader has to know about.",
         ],
         learn="aggregates, <code>std::variant</code>, <code>std::optional</code>, <code>std::string</code> as a member."),
    dict(session=1, file="include/orderbook/event.h", title="What the exchange reports back",
         why="The mirror image of commands: three facts the exchange can state. A trade names both orders and both "
             "accounts, and says which side arrived second (the taker).",
         choices=[
             "<b>Events are values, appended to a vector the caller owns.</b> The alternative is calling a listener "
             "function for each event. A vector is easier to test (look at what is in it) and the caller decides "
             "when and where to send them.",
         ],
         learn="more aggregates; reading a type from its members."),
    dict(session=1, file="include/orderbook/order_book.h", title="Three containers and their jobs",
         why="The heart of the design, stated before it is implemented. Read the comment at the top twice: it says why "
             "each container was chosen. Note the two type aliases, <code>Bids</code> and <code>Asks</code>: the same "
             "map with opposite sort orders, so that <code>begin()</code> is the best price on both sides.",
         choices=[
             "<b><code>std::map</code> for the price levels</b>, not a sorted <code>std::vector</code> and not an "
             "array indexed by price. A map never moves its elements, which matters because orders point at their "
             "level. A flat array indexed by price is faster and is how the fastest engines work, but needs a price "
             "range fixed in advance; it is a challenge.",
             "<b><code>std::unordered_map</code> owning the orders</b>. It gives the constant-time lookup that cancel "
             "needs, and it never moves an element once inserted, so a pointer to an <code>Order</code> stays good "
             "until that order is erased. A <code>std::vector&lt;Order&gt;</code> would move them every time it grew.",
             "<b>A member function template for <code>match</code></b>: one function body serves both sides of the "
             "book. The alternative is writing it twice, once for each map type, and fixing every bug twice.",
             "<b><code>explicit</code> on the one-argument constructor</b>, so a stray integer cannot silently turn "
             "into an order book.",
         ],
         learn="<code>std::map</code> with a comparator, <code>std::unordered_map</code>, type aliases inside a class, "
               "templates, <code>explicit</code>, nested types."),
    dict(session=1, file="src/order_book.cpp", title="Matching",
         why="The longest file of the session and the one to know cold. <code>submit</code> is twelve lines of policy; "
             "<code>match</code> is the loop that does the work; <code>erase</code> is where an order dies. Follow one "
             "order through all three with the tests open beside you.",
         choices=[
             "<b>The trade happens at the maker's price.</b> The order that was already resting set the price; the "
             "arriving order accepted it. Every real exchange works this way.",
             "<b>Self-trade prevention cancels the arriving order.</b> Other exchanges cancel the resting one, or "
             "both, or shrink both. Cancelling the newer one is the simplest rule that can never leave a crossed book.",
             "<b>An anonymous namespace for <code>crosses</code>.</b> It is a helper for this file only; the unnamed "
             "namespace makes it invisible to every other file, so its name cannot clash.",
             "<b>Structured bindings</b> (<code>const auto&amp; [price, level]</code>) to read a map entry without "
             "writing <code>.first</code> and <code>.second</code>.",
         ],
         learn="iterators, <code>begin()</code>, erasing while looping, references that die, <code>std::min</code>, "
               "the conditional operator, templates defined in a source file.",
         runs="19 tests in <code>test_order_book.cpp</code> should pass. Session 1 is done."),
    # ---------------------------------------------------------------- session 2
    dict(session=2, file="include/orderbook/balance.h", title="Available and reserved",
         why="Money comes in. A balance has two parts and four operations, and that is the whole of the exchange's "
             "accounting. Notice that there is no <code>set</code>: money can only move in the ways the class allows.",
         choices=[
             "<b>A class, because there is a rule</b>: neither part may go negative. Compare with <code>Order</code>.",
             "<b><code>reserve</code> returns <code>bool</code></b>. Not having enough money is an ordinary answer, "
             "not an error, and there is only one way it can fail. The <code>[[nodiscard]]</code> makes the compiler "
             "complain if a caller forgets to look.",
         ],
         learn="designing a small interface; <code>[[nodiscard]]</code>; getters defined in the class."),
    dict(session=2, file="src/balance.cpp", title="The four ways money moves",
         why="Each function is two or three lines and an assert. Type it, then read the tests: they are the clearest "
             "description of what reserved money means.",
         learn="asserts as documentation of what the caller must guarantee.",
         runs="6 tests in <code>test_balance.cpp</code> should pass."),
    dict(session=2, file="include/orderbook/account.h", title="Cash and holdings",
         why="An account is one cash balance and a vector of share balances, indexed by stock. Two versions of "
             "<code>cash()</code> appear: one for an account you may change, one for an account you may only read.",
         choices=[
             "<b>A vector indexed by <code>SymbolId</code></b>, not a map from symbol to balance. Symbol ids are "
             "0, 1, 2, …, so the index is the lookup. A map would hash or search to find what an index finds directly.",
         ],
         learn="<code>const</code> overloads, returning references, <code>std::vector</code> as a member."),
    dict(session=2, file="src/account.cpp", title="A holding on demand",
         why="One function. It grows the vector when asked for a stock the account has not touched. Read the warning "
             "in the header about references: growing a vector can move every element in it.",
         learn="<code>resize</code>, and why a reference into a vector can go stale.",
         runs="2 tests in <code>test_account.cpp</code> should pass."),
    dict(session=2, file="include/orderbook/exchange.h", title="Validate, reserve, settle",
         why="The class that owns everything: the list of stocks, each with its book, and the accounts. Every public "
             "function returns <code>std::expected</code>, which holds either the result or the reason for refusing. "
             "The comment explains why errors are values here and not exceptions.",
         choices=[
             "<b><code>std::expected</code> for rejections</b>, not exceptions and not a <code>bool</code> plus an "
             "out-parameter. A rejected order is normal business, thousands a day; exceptions are for what should "
             "not happen. And the return type forces the caller to deal with it.",
             "<b>Stocks in a <code>std::vector</code></b>, with the index as the id. Moving a <code>Symbol</code> when "
             "the vector grows is safe: a moved map keeps its nodes where they were.",
             "<b>Accessors return <code>const</code> pointers</b> (<code>const Symbol*</code>), null for 'no such "
             "thing'. A pointer says 'might be absent' where a reference cannot.",
         ],
         learn="<code>std::expected</code>, <code>std::string_view</code> parameters, <code>const</code> correctness "
               "across a whole class."),
    dict(session=2, file="src/exchange.cpp", title="The rules about money",
         why="The most important file after the order book. <code>submit</code> is the whole life of an order in "
             "thirty lines: refuse a reused id, validate, reserve, match, settle each trade, hand back what was not "
             "needed. Work the price-improvement test by hand until the numbers are obvious.",
         choices=[
             "<b>Order ids must only go up.</b> One comparison then guarantees no id is ever used twice. The "
             "alternative is remembering every id ever seen, which grows without limit.",
             "<b>Reserve before matching, release after.</b> The order's worst case is set aside first, so nothing "
             "that happens inside the book can spend money that is not there.",
             "<b>A market buy reserves what the book would charge right now.</b> It has no price of its own. Because "
             "the exchange does one thing at a time, the book cannot change between the quote and the trade.",
             "<b>The supply cap in <code>deposit</code></b> is written as <code>amount &gt; max_supply - issued</code>. "
             "Written the obvious way, <code>issued + amount &gt; max_supply</code>, the addition itself can overflow.",
             "<b><code>accounts_.at(id)</code></b> where the account must exist: <code>at</code> throws if it does "
             "not, <code>operator[]</code> would quietly create one.",
         ],
         learn="<code>std::unexpected</code>, <code>if</code> with an initialiser, <code>std::get_if</code>, "
               "<code>std::find_if</code> with a lambda, <code>static_cast</code>, <code>std::move</code>.",
         runs="25 tests in <code>test_exchange.cpp</code> and 4 storms in <code>test_storm.cpp</code> should pass. "
              "Session 2 is done."),
    # ---------------------------------------------------------------- session 3
    dict(session=3, file="include/orderbook/protocol.h", title="The wire format",
         why="The boundary of the system. The comment lists every command a person can type. Five free functions, no "
             "class: there is no state to keep between calls, so there is nothing for a class to protect.",
         choices=[
             "<b>Text, not binary.</b> You can type it and read the journal with your own eyes. Real exchanges use "
             "fixed-width binary messages; that is a challenge.",
             "<b>Free functions in a namespace</b>, not a class of static functions. C++ does not need a class to "
             "hold a function.",
         ],
         learn="free functions, a second <code>enum class</code>, <code>std::string_view</code>."),
    dict(session=3, file="src/protocol.cpp", title="Text to commands, events to text",
         why="The longest file, and the most repetitive: one small parser per command, one small formatter per event. "
             "The interesting parts are at the top: <code>split</code>, which cuts a line into fields without copying "
             "a single character; <code>parse_number</code>, a template that turns text into any integer type and "
             "refuses anything that is not exactly a number that fits; and <code>parse_money</code>, which reads "
             "<code>10.05</code> as 1,005 pence with no floating point. This file is the only place pounds and pence "
             "meet.",
         choices=[
             "<b><code>std::from_chars</code></b>, not <code>std::stoi</code> or <code>&gt;&gt;</code>. It does not "
             "throw, does not skip spaces, does not accept <code>12x</code>, ignores the system's language settings, "
             "and reports overflow.",
             "<b><code>std::string_view</code> fields in a fixed <code>std::array</code></b>: no allocation at all "
             "while parsing. The views point into the caller's line, so they must not outlive it.",
             "<b>No <code>default:</code> in the <code>switch</code> statements.</b> Add an enumerator and forget it "
             "here, and the build fails. A <code>default</code> would hide the omission.",
             "<b><code>std::visit</code> with a generic lambda</b> picks the right <code>format</code> for whatever "
             "the variant holds.",
         ],
         learn="function templates, <code>std::array</code>, <code>std::from_chars</code>, <code>std::format_to</code>, "
               "<code>std::visit</code>, overloading.",
         runs="10 tests in <code>test_protocol.cpp</code> should pass, three of them on reading and writing pounds."),
    dict(session=3, file="include/orderbook/journal.h", title="The exchange's memory",
         why="A class with one member and no destructor. Read the comment about the rule of zero: the file closes "
             "itself because <code>std::ofstream</code> knows how.",
         choices=[
             "<b>Journal the commands, not the trades.</b> Inputs are smaller, and the outputs can always be "
             "recomputed from them because the engine is deterministic.",
             "<b>Exceptions here.</b> A journal that cannot be opened or written is not business as usual; nothing "
             "nearby can fix it, so it travels up to <code>main</code>.",
         ],
         learn="resource management by member (the rule of zero), <code>std::filesystem::path</code>, constructors that can fail."),
    dict(session=3, file="src/journal.cpp", title="Append, flush, fail loudly",
         why="Three tiny functions. Each checks the stream after using it and throws if it has failed.",
         learn="member initialiser lists, <code>std::ofstream</code>, <code>throw</code>, stream state."),
    dict(session=3, file="include/orderbook/engine.h", title="Text in, text out",
         why="The class that ties the session together: one public function takes a line and appends the answer. "
             "Six private <code>apply</code> overloads, one per command.",
         choices=[
             "<b>A plain pointer to the journal</b> (<code>Journal*</code>), which may be null. The engine uses the "
             "journal but does not own it; a raw pointer is the honest way to say 'I am borrowing this, and it might "
             "not be there'. An owning pointer would be <code>std::unique_ptr</code>.",
             "<b>The event vector is a member</b>, cleared and reused for every command, so its memory is allocated "
             "once.",
         ],
         learn="overload sets, ownership versus borrowing, <code>std::istream</code> as a parameter."),
    dict(session=3, file="src/engine.cpp", title="Parse, journal, apply",
         why="<code>handle</code> is the whole pipeline in ten lines: parse, journal if it changes anything, apply. "
             "<code>replay</code> is the same pipeline fed from a file.",
         choices=[
             "<b>Write to the journal before applying.</b> If the process dies between the two, the command is "
             "replayed on restart. The other way round, a trade could be announced and then forgotten.",
             "<b>Rejected orders are journalled too</b>: a rejected order still uses up its id, and replay must "
             "arrive at the same next id.",
         ],
         learn="<code>std::visit</code> again, <code>std::holds_alternative</code>, <code>std::getline</code> on a stream.",
         runs="2 tests in <code>test_engine.cpp</code> and 4 in <code>test_replay.cpp</code> should pass."),
    dict(session=3, file="include/orderbook/log.h", title="One line to standard error",
         why="Two functions. Logging goes to standard error so that standard output carries events and nothing else.",
         learn="separating the two output streams."),
    dict(session=3, file="src/log.cpp", title="Levels and a timestamp",
         why="A file-level variable for the threshold, hidden in an anonymous namespace, and one function that "
             "formats the time with the C library.",
         choices=[
             "<b><code>std::strftime</code> for the timestamp</b>, not the newer <code>std::chrono</code> formatting, "
             "which the compiler on a Mac does not yet fully support.",
         ],
         learn="file-local state, comparing <code>enum class</code> values, <code>std::array</code> as a buffer."),
    dict(session=3, file="src/main.cpp", title="Options, signals, the read loop",
         why="The only file with a <code>main</code>. It reads options, replays the journal, then loops: read a line, "
             "handle it, write the answer. One <code>try</code> block around everything catches whatever could not be "
             "handled lower down. When this compiles you have a program you can type into.",
         choices=[
             "<b>Closing standard input from the signal handler.</b> A handler may call almost nothing safely. "
             "Closing the input makes the read loop see end-of-file and leave by its normal path, so every "
             "destructor runs.",
             "<b>Colour and words for a person, bare events for a program.</b> At a terminal each event is printed "
             "bold, in a colour, with a line under it saying what it means. Through a pipe the output is the wire "
             "format and nothing else. The program decides by asking where its output is going "
             "(<code>isatty</code>), which is what <code>ls</code> and <code>git</code> do. The alternatives: always "
             "colour, which corrupts the stream for every program that reads it; or a switch the person must "
             "remember, which means the plain, unreadable output is what a newcomer meets first.",
             "<b>Holding output until the input goes quiet</b> (<code>in_avail()</code>): under load, many commands "
             "are answered with one write, and the journal is always flushed first.",
             "<b><code>std::optional&lt;Journal&gt;</code></b>: there may or may not be a journal, and it must live "
             "as long as the engine uses it. <code>emplace</code> constructs it in place when needed.",
         ],
         learn="<code>argc</code>/<code>argv</code>, <code>std::cin</code>, <code>std::getline</code>, "
               "<code>try</code>/<code>catch</code>, exit codes, signals, a <code>constexpr</code> table, "
               "<code>std::find_if</code> with a lambda.",
         runs="5 command-line checks should pass: a short session, a stop and restart on a journal, a bad "
              "option, a clean exit, and bold, coloured answers when the output is a terminal. With the two programs added to your build file, the checker "
              "then builds the whole project with it and shows 24 of 24. You now have the exchange. Type into it."),
]

# The build file. Written first, in Session 0, and grown with every source file.
BUILD = dict(
    file="CMakeLists.txt", title="The build, written down",
    blurb="One file, and the only one that is not C++. It says what the project is made of; CMake turns that into "
          "the compiler commands you typed by hand. You write its top now and add to it each time a source file is "
          "finished, so that from your fourth file onwards one command builds and tests everything you have.",
    why="A professional starts a project here. It is short, it is read far more often than it is changed, and every "
        "line is a decision about how the code is compiled: which language, which warnings, what is a library and "
        "what is a program. Type the top of it now, as far as the <code>endif()</code> that closes the checker switch. "
        "The rest arrives a few lines at a time; the table in Session 0, step 8, says when.",
    choices=[
        "<b>Every source file is named</b>, not gathered with a pattern such as <code>src/*.cpp</code>. A pattern "
        "looks tidier, but CMake only looks at the folder when it configures, so a new file is silently left out of "
        "the build until somebody re-runs it. Naming the file makes adding one a deliberate, reviewable edit.",
        "<b>The engine is a library</b>, and the program, the tests and the benchmark each link it. The alternative, "
        "listing the nine source files three times, compiles everything three times and lets the three lists drift apart.",
        "<b>Warnings live in their own target</b>, <code>orderbook_warnings</code>, which holds flags and no code. The "
        "alternative is one global setting for the whole build, which would also switch every warning on, as an "
        "error, for Catch2's source when it is downloaded: other people's code would then fail your build.",
        "<b>Flags are attached to targets</b> (<code>target_compile_options</code>), never set globally. A target "
        "carries what it needs and passes on only what it says it passes on. This is the difference between CMake "
        "written this decade and CMake written before it, and you will see both in other people's projects.",
        "<b>Catch2 is found, or else fetched at a pinned version.</b> Requiring it to be installed is simpler and "
        "fails on a clean machine. Always downloading it is slow and needs a network. Pinning the version means the "
        "build is the same next year as today.",
        "<b>Release by default.</b> CMake's own default is no build type at all, which means no optimisation and no "
        "debug information: the worst of both. An exchange is measured in nanoseconds, so the plain command gives "
        "the fast build, and the debug and checked builds are asked for by name.",
    ],
    learn="targets, libraries and programs; what <code>PUBLIC</code>, <code>PRIVATE</code> and <code>INTERFACE</code> "
          "pass on; options and build types; finding a library someone else wrote.",
    runs="5 build checks should pass: CMake can read it, it compiles every source file you have finished, it lists "
         "every test that can run so far, the warnings and the language version are right, and the checker switch works.")


def _added(*files: str) -> str:
    return " and ".join(f"<code>{file}</code>" for file in files)


# When each part of the build file is written. `after` is the step that triggers it.
GROWTH = [
    dict(when="Session 0",
         add="The top of the file: from <code>cmake_minimum_required</code> down to the <code>endif()</code> that "
             "closes <code>if(ORDERBOOK_SANITIZE)</code>",
         then="Nothing to build yet. CMake reads the file and accepts it."),
    dict(after="src/price_level.cpp", when="<code>price_level.cpp</code>",
         add="The library, with its first source file: <code>add_library(orderbook_engine STATIC …)</code> and the two "
             "lines under it. And the whole tests block, from <code>include(CTest)</code> to the last "
             "<code>endif()</code>, listing one test file: " + _added("tests/test_price_level.cpp"),
         then="6 tests",
         remind="this is your first source file, so the library is born here. Add the <code>add_library</code> block "
                "with <code>src/price_level.cpp</code> in it, and the tests block with <code>tests/test_price_level.cpp</code>. "
                "The <a href=\"#step0\">build file's walkthrough</a> explains both."),
    dict(after="src/order_book.cpp", when="<code>order_book.cpp</code>",
         add=_added("src/order_book.cpp") + " to the library; " + _added("tests/test_order_book.cpp") + " to the tests",
         then="25 tests: Session 1 is done"),
    dict(after="src/balance.cpp", when="<code>balance.cpp</code>",
         add=_added("src/balance.cpp") + " to the library; " + _added("tests/test_balance.cpp") + " to the tests",
         then="31 tests"),
    dict(after="src/account.cpp", when="<code>account.cpp</code>",
         add=_added("src/account.cpp") + " to the library; " + _added("tests/test_account.cpp") + " to the tests",
         then="33 tests"),
    dict(after="src/exchange.cpp", when="<code>exchange.cpp</code>",
         add=_added("src/exchange.cpp") + " to the library; " + _added("tests/test_exchange.cpp", "tests/test_storm.cpp")
             + " to the tests",
         then="62 tests: Session 2 is done"),
    dict(after="src/protocol.cpp", when="<code>protocol.cpp</code>",
         add=_added("src/protocol.cpp") + " to the library; " + _added("tests/test_protocol.cpp") + " to the tests",
         then="72 tests"),
    dict(after="src/journal.cpp", when="<code>journal.cpp</code>",
         add=_added("src/journal.cpp") + " to the library",
         then="72 tests, as before; the journal is tested through the engine"),
    dict(after="src/engine.cpp", when="<code>engine.cpp</code>",
         add=_added("src/engine.cpp") + " to the library; " + _added("tests/test_engine.cpp", "tests/test_replay.cpp")
             + " to the tests",
         then="78 tests: every test there is"),
    dict(after="src/log.cpp", when="<code>log.cpp</code>",
         add=_added("src/log.cpp") + " to the library",
         then="78 tests, as before"),
    dict(after="src/main.cpp", when="<code>main.cpp</code>",
         add="The two programs, each an <code>add_executable</code> line and a <code>target_link_libraries</code> "
             "line: <code>orderbook</code> from <code>src/main.cpp</code>, and <code>orderbook_bench</code> from "
             "<code>bench/bench.cpp</code>",
         then="<code>build/orderbook</code>, the exchange, and <code>build/orderbook_bench</code>",
         remind="add the two programs: <code>add_executable(orderbook src/main.cpp)</code> and "
                "<code>add_executable(orderbook_bench bench/bench.cpp)</code>, each followed by its "
                "<code>target_link_libraries</code> line. Your build file is now complete."),
]
for _row in GROWTH:
    if "after" in _row and "remind" not in _row:
        _row["remind"] = "add " + _row["add"] + "."

