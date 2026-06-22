#include<stdio.h>
#include<string.h>

int main(void) {
    char str[20];
    int cnt, i;

    printf("Please enter a string > ");
    fgets(str, sizeof(str), stdin); // Use fgets to read strings with spaces
    
    // Remove newline character if it exists in the input
    if(str[strlen(str)-1] == '\n') {
        str[strlen(str)-1] = '\0';
    }

    cnt = 0;
    for(i=0; i<strlen(str); i++) {
        if((str[i] >= 'a' && str[i] <= 'z') && (str[i] == 'a' || str[i] == 'e' || str[i] == 'i' || str[i] == 'o' || str[i] == 'u')) {
            cnt++;
        } else if((str[i] >= 'A' && str[i] <= 'Z') && (str[i] == 'A' || str[i] == 'E' || str[i] == 'I' || str[i] == 'O' || str[i] == 'U')) {
            cnt++;
        } else if(str[i] == 'y'){ // Handle the case where 'y' can act as a vowel depending on context
            if (i > 0 && (str[i-1] == 'a' || str[i-1] == 'e' || str[i-1] == 'i' || str[i-1] == 'o' || str[i-1] == 'u') ) {
                cnt++;
            }
        }
    }

    printf("The number of syllables is %d.\n", cnt);
    
    return 0;
}