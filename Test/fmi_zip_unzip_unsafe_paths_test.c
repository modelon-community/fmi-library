/*
    Copyright (C) 2026 Modelon AB

    This program is free software: you can redistribute it and/or modify
    it under the terms of the BSD style license.

     This program is distributed in the hope that it will be useful,
    but WITHOUT ANY WARRANTY; without even the implied warranty of
    MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
    FMILIB_License.txt file for more details.

    You should have received a copy of the FMILIB_License.txt file
    along with this program. If not, contact Modelon AB <http://www.modelon.com>.
*/

#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include <JM/jm_types.h>
#include <JM/jm_callbacks.h>
#include <JM/jm_portability.h>
#include <FMI/fmi_zip_unzip.h>
#include "config_test.h"

/*
 * Unzips an archive whose entry names try to escape the output folder
 * ("zip slip") and checks that every entry ends up inside it.
 *
 * Entries in try_to_uncompress_unsafe_paths.zip:
 *   ok/inside.txt
 *   ../zipslip_dotdot.txt
 *   sub/../../zipslip_nested.txt
 *   /zipslip_abs.txt
 *   ..\..\zipslip_backslash.txt   (literal backslashes)
 *   C:/zipslip_drive.txt
 */

#define BASE_DIR TEST_OUTPUT_FOLDER "/unsafe_paths"
#define OUT_DIR  BASE_DIR "/out"

static void importlogger(jm_callbacks* c, jm_string module, jm_log_level_enu_t log_level, jm_string message)
{
    printf("module = %s, log level = %d: %s\n", module, log_level, message);
}

static int file_exists(const char* path)
{
    FILE* f = fopen(path, "rb");
    if (f) {
        fclose(f);
        return 1;
    }
    return 0;
}

static int expect(const char* path, int should_exist)
{
    if (file_exists(path) != should_exist) {
        printf("FAIL: %s %s\n", path, should_exist ? "was not extracted" : "was written outside the output folder");
        return 1;
    }
    return 0;
}

int main(int argc, char *argv[])
{
    jm_callbacks callbacks;
    jm_status_enu_t status;
    int failures = 0;

    callbacks.malloc = malloc;
    callbacks.calloc = calloc;
    callbacks.realloc = realloc;
    callbacks.free = free;
    callbacks.logger = importlogger;
    callbacks.log_level = jm_log_level_debug;
    callbacks.context = 0;

    /* Start from an empty folder; removing it fails harmlessly on the first run. */
    jm_rmdir(&callbacks, BASE_DIR);
    if (jm_mkdir(&callbacks, BASE_DIR) != jm_status_success ||
        jm_mkdir(&callbacks, OUT_DIR) != jm_status_success) {
        return CTEST_RETURN_FAIL;
    }

    status = fmi_zip_unzip(FMIL_TEST_DIR "/try_to_uncompress_unsafe_paths.zip", OUT_DIR, &callbacks);
    if (status != jm_status_success) {
        printf("FAIL: fmi_zip_unzip returned %d\n", (int)status);
        return CTEST_RETURN_FAIL;
    }

    /* Every entry is extracted under OUT_DIR, with the unsafe parts removed. */
    failures += expect(OUT_DIR "/ok/inside.txt", 1);
    failures += expect(OUT_DIR "/zipslip_dotdot.txt", 1);
    failures += expect(OUT_DIR "/zipslip_nested.txt", 1);
    failures += expect(OUT_DIR "/zipslip_abs.txt", 1);
    failures += expect(OUT_DIR "/zipslip_backslash.txt", 1);
#ifdef _WIN32
    failures += expect(OUT_DIR "/zipslip_drive.txt", 1);
#else
    /* "C:" is an ordinary directory name outside Windows. */
    failures += expect(OUT_DIR "/C:/zipslip_drive.txt", 1);
#endif

    /* Nothing is written next to or above the output folder. */
    failures += expect(BASE_DIR "/zipslip_dotdot.txt", 0);
    failures += expect(BASE_DIR "/zipslip_nested.txt", 0);
    failures += expect(TEST_OUTPUT_FOLDER "/zipslip_nested.txt", 0);
    failures += expect(TEST_OUTPUT_FOLDER "/zipslip_backslash.txt", 0);

    if (failures) {
        printf("%d unsafe path check(s) failed\n", failures);
        return CTEST_RETURN_FAIL;
    }
    printf("All entries were extracted inside %s\n", OUT_DIR);
    return CTEST_RETURN_SUCCESS;
}
