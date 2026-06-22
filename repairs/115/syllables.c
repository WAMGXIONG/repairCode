#include <stdio.h>
#include <string.h>

int main() {
    char inputString[20];
    int length, i, syl;
    const char vowels[] = "aeiouy"; // Using a constant array for better readability and safety
    
    printf("Please enter a string > ");
    if (fgets(inputString, sizeof(inputString), stdin) != NULL) {
        // Remove trailing newline character if present
        inputString[strcspn(inputString, "\n")] = 0;
        
        length = strlen(inputString);
        syl = 0;

        for (i = 0; i < length; ++i) {
            char c = tolower(inputString[i]); // Convert to lowercase for a case-insensitive check
            
            if (strchr(vowels, c)) {
                syl++;
                // Skip over consecutive vowels
                while (inputString[i+1] && strchr(vowels, inputString[i+1])) {
                    i++;
                    syl++;
                }
            }
        }
        
        printf("The number of syllables is %d.\n", syl);
    }

    return 0;
}