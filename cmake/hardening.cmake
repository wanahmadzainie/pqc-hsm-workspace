# SPDX-License-Identifier: LicenseRef-Proprietary
# Language-scoped warnings, static analysis, sanitizers, and target-aware hardening flags.

include_guard(GLOBAL)

option(HSM_ENABLE_GCC_ANALYZER "Enable GCC -fanalyzer on C translation units in common/ and firmware/rpu/" ON)
option(HSM_ENABLE_SANITIZERS "Enable ASan and UBSan on Host builds" OFF)

set(HSM_C_WARN_FLAGS
    -std=c11
    -Wall
    -Wextra
    -Werror
    -Wpedantic
    -Wshadow
    -Wconversion
)

set(HSM_CXX_STD_FLAG "-std=c++20")
if(CMAKE_CXX_COMPILER_LOADED AND CMAKE_CXX_COMPILER_ID STREQUAL "GNU")
    if(CMAKE_CXX_COMPILER_VERSION VERSION_LESS "10.0")
        set(HSM_CXX_STD_FLAG "-std=c++17")
    endif()
endif()

set(HSM_CXX_WARN_FLAGS
    ${HSM_CXX_STD_FLAG}
    -Wall
    -Wextra
    -Werror
    -Wpedantic
    -Wshadow
    -Wconversion
)

function(hsm_apply_hardening target_name)
    get_target_property(_target_type "${target_name}" TYPE)
    file(RELATIVE_PATH _rel_src_dir "${CMAKE_SOURCE_DIR}" "${CMAKE_CURRENT_SOURCE_DIR}")

    target_compile_options("${target_name}" PRIVATE
        $<$<COMPILE_LANGUAGE:C>:${HSM_C_WARN_FLAGS}>
        $<$<COMPILE_LANGUAGE:CXX>:${HSM_CXX_WARN_FLAGS}>
    )

    if(HSM_ENABLE_GCC_ANALYZER AND CMAKE_C_COMPILER_ID STREQUAL "GNU")
        if(_rel_src_dir MATCHES "^(common|firmware/rpu)(/|$)")
            target_compile_options("${target_name}" PRIVATE
                $<$<COMPILE_LANGUAGE:C>:-fanalyzer>
            )
        endif()
    endif()

    if(HSM_TARGET_DOMAIN STREQUAL "HOST" OR HSM_TARGET_DOMAIN STREQUAL "APU")
        target_compile_options("${target_name}" PRIVATE
            -fstack-protector-strong
            -Wformat=2
            -Wformat-security
        )

        if(_target_type STREQUAL "EXECUTABLE")
            target_compile_options("${target_name}" PRIVATE -fPIE)
            target_link_options("${target_name}" PRIVATE
                -pie
                -Wl,-z,relro,-z,now
                -Wl,-z,noexecstack
            )
        elseif(_target_type STREQUAL "SHARED_LIBRARY")
            set_target_properties("${target_name}" PROPERTIES POSITION_INDEPENDENT_CODE ON)
            target_link_options("${target_name}" PRIVATE
                -Wl,-z,relro,-z,now
                -Wl,-z,noexecstack
            )
        elseif(_target_type STREQUAL "STATIC_LIBRARY")
            set_target_properties("${target_name}" PROPERTIES POSITION_INDEPENDENT_CODE ON)
        endif()

        if(HSM_ENABLE_SANITIZERS AND HSM_TARGET_DOMAIN STREQUAL "HOST")
            target_compile_options("${target_name}" PRIVATE
                -fsanitize=address,undefined
                -fno-omit-frame-pointer
            )
            if(_target_type STREQUAL "EXECUTABLE" OR _target_type STREQUAL "SHARED_LIBRARY")
                target_link_options("${target_name}" PRIVATE
                    -fsanitize=address,undefined
                )
            endif()
        endif()
    elseif(HSM_TARGET_DOMAIN STREQUAL "RPU")
        target_compile_options("${target_name}" PRIVATE
            -ffunction-sections
            -fdata-sections
            $<$<COMPILE_LANGUAGE:CXX>:-fno-exceptions;-fno-rtti>
        )
        if(_target_type STREQUAL "EXECUTABLE")
            target_link_options("${target_name}" PRIVATE -Wl,--gc-sections)
        endif()
    endif()
endfunction()
