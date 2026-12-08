// Build:  clang++ -std=c++20 32_older.cpp -o 32_older
#include <cstdio>    // std::printf: C's way of printing
#include <cstdlib>   // std::malloc and std::free: C's way of asking for memory
#include <cstring>   // std::strlen: counts the characters in a C string

#define MAX_CATS 4
#define SQUARE(x) ((x) * (x))

typedef unsigned char u8;

typedef struct
{
    const char* name;
    u8 isKitten;
} CatRecord;

enum Room
{
    ROOM_KITCHEN,
    ROOM_BEDROOM
};

int main()
{
    CatRecord cats [MAX_CATS] =
    {
        {"Misato", 1}, {"Pen Pen", 1}, {"Ranni", 0}, {"Big Man", 0}
    };

    int kittens = 0;
    int i;
    for (i = 0; i < MAX_CATS; i++)
    {
        if (cats[i].isKitten)
        {
            kittens++;
        }
    }

    int* lapTimes = (int*) std::malloc(MAX_CATS * sizeof(int));
    if (lapTimes == NULL)
    {
        return 1;
    }
    lapTimes[0] = SQUARE(3);

    std::printf("%d kittens out of %d cats\n", kittens, MAX_CATS);
    std::printf("%s is %d letters long\n", cats[0].name, (int) std::strlen(cats[0].name));
    std::printf("the macro gave %d\n", lapTimes[0]);
    std::free(lapTimes);

    Room room = ROOM_BEDROOM;
    int roomAsNumber = room;
    std::printf("ROOM_BEDROOM is %d\n", roomAsNumber);
    return 0;
}
