#include <sandbox.h>
#include <stdlib.h>
#include <stdio.h>
#include <string.h>
#include "KclipPasteSandbox.h"
int kclip_apply_paste_sandbox(const char *vault_container) {
    if (!vault_container || vault_container[0] != '/') return -1;
    size_t length = strlen(vault_container);
    char *escaped = malloc(length * 2 + 1);
    char *profile = malloc(length * 2 + 200);
    if (!escaped || !profile) { free(escaped); free(profile); return -1; }
    size_t at = 0;
    for (size_t i = 0; i < length; i++) {
        unsigned char c = (unsigned char)vault_container[i];
        if (c < 32) { free(escaped); free(profile); return -1; }
        if (c == '"' || c == '\\') escaped[at++] = '\\';
        escaped[at++] = (char)c;
    }
    escaped[at] = 0;
    snprintf(profile, length * 2 + 200, "(version 1)(allow default)(deny network*)(deny file-read* file-write* (subpath \"%s\"))", escaped);
    char *error = 0;
    int result = sandbox_init(profile, 0, &error);
    if (error) sandbox_free_error(error);
    free(escaped); free(profile);
    return result;
}
