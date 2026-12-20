// SPDX-License-Identifier: Apache-2.0
// Sends one journal entry made of the FIELD=value lines on standard input, as
// "logger --journald" does. Neither BusyBox nor util-linux can do that here.

#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/uio.h>
#include <systemd/sd-journal.h>

#define MAX_FIELDS 32

int main(void)
{
    struct iovec fields[MAX_FIELDS];
    int count = 0;
    char* line = NULL;
    size_t size = 0;
    ssize_t length;

    while ((length = getline(&line, &size, stdin)) > 0)
    {
        if (line[length - 1] == '\n')
        {
            line[--length] = '\0';
        }
        if (length == 0)
        {
            continue;
        }
        if (!strchr(line, '=') || count == MAX_FIELDS)
        {
            fprintf(stderr, "journal-send: expected up to %d FIELD=value lines\n",
                    MAX_FIELDS);
            return EXIT_FAILURE;
        }
        fields[count].iov_base = line;
        fields[count++].iov_len = (size_t)length;
        line = NULL;
        size = 0;
    }

    int rc = count ? sd_journal_sendv(fields, count) : -1;
    if (rc < 0)
    {
        fprintf(stderr, "journal-send: could not send the entry: %s\n",
                count ? strerror(-rc) : "no fields");
        return EXIT_FAILURE;
    }
    return EXIT_SUCCESS;
}
