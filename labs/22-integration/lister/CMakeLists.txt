# CMakeLists.txt - finds libtrack with pkg-config, like most small projects.
cmake_minimum_required(VERSION 3.16)
project(lister C)
find_package(PkgConfig REQUIRED)
pkg_check_modules(TRACK REQUIRED IMPORTED_TARGET track>=1.0)
add_executable(lister lister.c)
target_link_libraries(lister PRIVATE PkgConfig::TRACK)
install(TARGETS lister RUNTIME DESTINATION bin)
