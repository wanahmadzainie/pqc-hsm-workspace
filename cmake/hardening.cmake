# Shared compiler hardening & deterministic build flags (SLSA / IEC 62443-4-1)
add_compile_options(
    -Wall
    -Wextra
    -Werror
    -Wformat=2
    -Wconversion
    -Wshadow
    -fno-common
)

if(NOT MSVC)
    add_compile_options(-ffile-prefix-map=${CMAKE_SOURCE_DIR}=.)
endif()
