#include <stdio.h>
#include <string.h>
//

int main() {
    char array[256]; // Increase buffer size for longer inputs
    char vowels[] = {'a','e','i','o','u','y'};
    int i, count = 0; // Initialize count to 0

    printf("Please enter a string > ");
    fgets(array, sizeof(array), stdin); // Read input into array

    for (i = 0; i < strlen(array); i++) {
        if (array[i] == '\n') break; // Stop at newline character

        for (int d = 0; d < 6; d++) {
            if (tolower(array[i]) == vowels[d]) {
                count++;
                break;
            }
        }
    }

    printf("The number of syllables is %d.\n", count);

    return 0;
}