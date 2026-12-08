// Build:  clang++ -std=c++20 26_hashes.cpp -o 26_hashes
#include <cstddef>         // std::size_t: the whole-number type used for sizes and positions
#include <functional>      // std::hash: turns a key into a whole number
#include <iostream>        // std::cout: prints text to the terminal
#include <string>          // std::string: text that looks after its own memory
#include <unordered_map>   // std::unordered_map: a hash table from key to value
#include <unordered_set>   // std::unordered_set: a hash table of keys

struct LapKey
{
    int session;
    int lap;

    bool
    operator==(const LapKey& other) const = default;
};

struct LapKeyHash
{
    std::size_t
    operator()(const LapKey& key) const
    {
        return static_cast<std::size_t>(key.session) * 1000 + static_cast<std::size_t>(key.lap);
    }
};

int main()
{
    std::unordered_map<std::string, int> gramsEatenBy {};
    gramsEatenBy["Misato"] = 30;
    gramsEatenBy["Pen Pen"] = 20;
    gramsEatenBy["Ranni"] = 45;
    gramsEatenBy["Misato"] += 5;

    auto found {gramsEatenBy.find("Ranni")};
    if (found != gramsEatenBy.end())
    {
        std::cout << found->first << " ate " << found->second << "\n";
    }
    std::cout << "Misato ate " << gramsEatenBy.at("Misato") << "\n";
    std::cout << "Big Man is in the table: " << gramsEatenBy.contains("Big Man") << "\n";

    std::size_t hashOfName {std::hash<std::string> {}("Misato")};
    std::size_t bucketByHand {hashOfName % gramsEatenBy.bucket_count()};
    std::cout << gramsEatenBy.bucket_count() << " buckets. Bucket worked out by hand matches: ";
    std::cout << (bucketByHand == gramsEatenBy.bucket("Misato")) << "\n";
    std::cout << "load factor " << gramsEatenBy.load_factor() << "\n";

    gramsEatenBy.erase("Pen Pen");
    std::cout << gramsEatenBy.size() << " cats left in the table\n";

    std::unordered_set<int> orderNumbersSeen {};
    orderNumbersSeen.insert(1001);
    auto repeat {orderNumbersSeen.insert(1001)};
    std::cout << "1001 added a second time: " << repeat.second << "\n";

    std::unordered_map<LapKey, int, LapKeyHash> lapTimeFor {};
    lapTimeFor[LapKey {2, 7}] = 83456;
    std::cout << "session 2, lap 7: " << lapTimeFor.at(LapKey {2, 7}) << "\n";
    return 0;
}
