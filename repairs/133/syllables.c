#include <stdio.h>
#include <string.h>
#define STR_LEN 21

int main(void) {
    char word[STR_LEN];
    int i, count;

    printf("Please enter a string > ");
    fgets(word, sizeof(word), stdin); // Use fgets to read strings with spaces correctly

    count = 0;
    for (i = 0; i < strlen(word); i++) {
        char ch = tolower(word[i]); // Convert to lowercase to handle cases like 'W' and 'w'
        if (ch == 'a' || ch == 'e' || ch == 'i' || ch == 'o' || ch == 'u' || ch == 'y') {
            count++; // Increment count when a vowel is found, not after the loop
            // If we increment after the loop, it will only count the last vowel in case of multiple vowels in a word
        } else if (ch == 'w' && i < strlen(word) - 1 && word[i + 1] == 'u') {
            count++; // Special case for 'wu' which should be considered as one syllable
            i++; // Skip the next character to avoid double counting
        }
    }

    if (count > 0) {
        printf("The number of syllables is %d.\n", count);
    } else {
        printf("The input string does not contain any syllables.\n");
    }

    return 0;
}