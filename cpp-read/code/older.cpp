// Build:  clang++ -std=c++20 older.cpp -o older
// Older C++ and C-style code that you will still meet. It all still compiles.
#include <cstdio>     // printf: C's way of printing
#include <cstdlib>    // NULL, malloc, free: C's null pointer and C's heap functions
#include <cstring>    // strlen: length of a C string
#include <vector>     // std::vector: a growable array

typedef unsigned long OrderId;

#define MAX_CATS 4

struct LegacyCat
{
    char name[16];
    int gramsEaten;
};

int main()
{
    OrderId nextOrder = 42;
    int* nobody = NULL;
    double exactGrams = 37.9;
    int roughGrams = (int)exactGrams;

    std::vector<int> meals;
    meals.push_back(40);
    meals.push_back(35);
    for (std::vector<int>::iterator it = meals.begin(); it != meals.end(); ++it)
    {
        printf("%d grams\n", *it);
    }

    int counts[MAX_CATS] = {0};
    const char* catName = "Misato";
    size_t letters = strlen(catName);

    LegacyCat* cat = (LegacyCat*)malloc(sizeof(LegacyCat));
    cat->gramsEaten = roughGrams;
    free(cat);

    printf("%lu %d %d %zu\n", nextOrder, nobody == NULL, counts[0], letters);
    return 0;
}
