# arm64.cmake - toolchain file: cross-compiler, and where to look for libraries.
set(CMAKE_SYSTEM_NAME Linux)
set(CMAKE_SYSTEM_PROCESSOR aarch64)
set(CMAKE_C_COMPILER aarch64-linux-gnu-gcc)
set(CMAKE_FIND_ROOT_PATH $ENV{STAGING})
set(CMAKE_FIND_ROOT_PATH_MODE_PROGRAM NEVER)   # programs of the host
set(CMAKE_FIND_ROOT_PATH_MODE_LIBRARY ONLY)    # libraries and headers of the target
set(CMAKE_FIND_ROOT_PATH_MODE_INCLUDE ONLY)
