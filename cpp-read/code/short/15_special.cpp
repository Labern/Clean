// Build:  clang++ -std=c++20 15_special.cpp -o 15_special
#include <iostream>   // std::cout: prints text to the terminal
#include <utility>    // std::move: marks an object as one that may be emptied

class LapTimes
{
public:
    explicit LapTimes(int count)
        : times_ {new int [count] {}}
        , count_ {count}
    {
        std::cout << "  constructor: a new row of " << count_ << "\n";
    }

    ~LapTimes()
    {
        delete [] times_;
        std::cout << "  destructor: a row of " << count_ << " dies\n";
    }

    LapTimes(const LapTimes& other)
        : times_ {new int [other.count_]}
        , count_ {other.count_}
    {
        for (int position {0}; position < count_; ++position)
        {
            times_[position] = other.times_[position];
        }
        std::cout << "  copy constructor: a second row, same values\n";
    }

    LapTimes&
    operator=(const LapTimes& other)
    {
        if (this != &other)
        {
            int* freshRow {new int [other.count_]};
            for (int position {0}; position < other.count_; ++position)
            {
                freshRow[position] = other.times_[position];
            }
            delete [] times_;
            times_ = freshRow;
            count_ = other.count_;
        }
        std::cout << "  copy assignment: old row released, values copied in\n";
        return *this;
    }

    LapTimes(LapTimes&& other) noexcept
        : times_ {other.times_}
        , count_ {other.count_}
    {
        other.times_ = nullptr;
        other.count_ = 0;
        std::cout << "  move constructor: the row changed hands\n";
    }

    LapTimes&
    operator=(LapTimes&& other) noexcept
    {
        if (this != &other)
        {
            delete [] times_;
            times_ = other.times_;
            count_ = other.count_;
            other.times_ = nullptr;
            other.count_ = 0;
        }
        std::cout << "  move assignment: old row released, the other row taken\n";
        return *this;
    }

    int count() const
    {
        return count_;
    }

private:
    int* times_;
    int count_;
};

LapTimes practiceSession()
{
    LapTimes session {2};
    return session;
}

int main()
{
    std::cout << "LapTimes qualifying {3};\n";
    LapTimes qualifying {3};

    std::cout << "LapTimes copyOfQualifying {qualifying};\n";
    LapTimes copyOfQualifying {qualifying};

    std::cout << "LapTimes alsoACopy = qualifying;\n";
    LapTimes alsoACopy = qualifying;

    std::cout << "LapTimes race {5};  then  race = qualifying;\n";
    LapTimes race {5};
    race = qualifying;

    std::cout << "LapTimes takenOver {std::move(race)};\n";
    LapTimes takenOver {std::move(race)};
    std::cout << "  race now holds " << race.count() << "\n";

    std::cout << "alsoACopy = practiceSession();\n";
    alsoACopy = practiceSession();

    std::cout << "closing brace of main\n";
    return 0;
}
