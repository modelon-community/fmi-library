The contents of the zlib-1.4 folder correspond to zlib release 1.4,
https://github.com/madler/zlib/tree/v1.4,
with one modification: include unistd.h in gzguts.h for non-windows platforms
to work around https://github.com/madler/zlib/issues/1044

The zlib CMake build is used unmodified; Config.cmake/fmizlib.cmake configures it
as a static-only library (ZLIB_BUILD_SHARED=OFF, ZLIB_BUILD_TESTING=OFF).
