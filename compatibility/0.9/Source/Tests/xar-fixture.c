#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include "xar.h"

static void require(int ok, const char *check) {
    if (!ok) {
        fprintf(stderr, "PD_XAR_FAIL %s\n", check);
        exit(1);
    }
}

int main(void) {
    char baseline[] = "PureDarwin xar roundtrip\n";
    const char *archivePath = "/tmp/puredarwin-test.xar";
    const char *destinationPath = "/tmp/puredarwin-test-output.txt";
    unlink(archivePath);
    unlink(destinationPath);
    xar_t archive = xar_open(archivePath, WRITE);
    require(archive != NULL, "create archive");
    require(xar_opt_set(archive, XAR_OPT_TOCCKSUM, "sha256") == 0, "configure SHA256 TOC checksum");
    require(xar_opt_set(archive, XAR_OPT_FILECKSUM, "sha256") == 0, "configure SHA256 file checksum");
    require(xar_add_frombuffer(archive, NULL, "test.txt", baseline, sizeof(baseline)) != NULL, "archive buffer");
    require(xar_close(archive) == 0, "finish archive");
    archive = xar_open(archivePath, READ);
    require(archive != NULL, "open with checksum validation");
    xar_iter_t iterator = xar_iter_new();
    require(iterator != NULL, "make iterator");
    xar_file_t file = xar_file_first(archive, iterator);
    require(file != NULL, "read entry");
    char *name = xar_get_safe_path(file);
    require(name && strcmp(name, "test.txt") == 0, "entry name");
    free(name);
    require(xar_extract_tofile(archive, file, destinationPath) == 0, "extract file");
    xar_iter_free(iterator);
    require(xar_close(archive) == 0, "close archive");
    FILE *result = fopen(destinationPath, "rb");
    require(result != NULL, "open payload");
    char decoded[sizeof(baseline)];
    require(fread(decoded, 1, sizeof(decoded), result) == sizeof(decoded) &&
            memcmp(decoded, baseline, sizeof(decoded)) == 0, "extracted bytes");
    fclose(result);
    unlink(archivePath);
    unlink(destinationPath);
    puts("PD_XAR_PASS SHA256 archive write, validated reopen, extracted bytes");
    return 0;
}
