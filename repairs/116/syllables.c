#include<stdio.h>
#include<string.h>

int main ()
{
    char inputString[20];
    int length, k, j, syl;
    const char *vowels = "aeiouy";
    char temp;

    syl = 0;
    
    printf("Please enter a string > ");
    fgets(inputString, sizeof(inputString), stdin); // Use fgets to avoid buffer overflow

    length = strlen(inputString);

    for(k = 0; k < length; k++)
    {
        temp = inputString[k];

        if (strchr(vowels, temp)) // Check if the character is a vowel
        {
            if (k + 1 < length && strchr(vowels, inputString[k+1]))
            {
                // If current and next characters are vowels, increment by 2 to account for a diphthong
                syl += 2;
                k++; // Skip the next character as it's already counted
            }
            else
            {
                syl += 1;
            }
        }
    }

    printf("The number of syllables is %d.\n", syl);
    return 0;
}