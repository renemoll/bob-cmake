#
# This Source Code Form is subject to the terms of the Mozilla Public
# License, v. 2.0. If a copy of the MPL was not distributed with this
# file, You can obtain one at https://mozilla.org/MPL/2.0/.
#
# SPDX-FileCopyrightText: 2025-2026 René Moll
# SPDX-License-Identifier: MPL-2.0
#

#
# Cross-compiler configuration for ARM Cortex-M
#

set(CMAKE_SYSTEM_NAME 		"Generic")
set(CMAKE_SYSTEM_PROCESSOR 	"arm")

set(CMAKE_ASM_COMPILER_ID "GNU")
set(CMAKE_C_COMPILER_ID   "GNU")
set(CMAKE_CXX_COMPILER_ID "GNU")

#
# Find my compiler
#
set(TOOLCHAIN_PREFIX   "arm-none-eabi-")

set(CMAKE_C_COMPILER   "${TOOLCHAIN_PREFIX}gcc")
set(CMAKE_ASM_COMPILER "${CMAKE_C_COMPILER}")
set(CMAKE_CXX_COMPILER "${TOOLCHAIN_PREFIX}g++")
set(TOOLCHAIN_SIZE     "${TOOLCHAIN_PREFIX}size")

#
# CMAKE configuration
#
# These variables change the behaviour of where various `find_*` commands search:
# - CMAKE_FIND_ROOT_PATH specified where the target environment can be found.
# - CMAKE_FIND_ROOT_PATH_MODE_PROGRAM influences `find_program`.
# - CMAKE_FIND_ROOT_PATH_MODE_LIBRARY influences `find_library`.
# - CMAKE_FIND_ROOT_PATH_MODE_INCLUDE influences `find_path` and `find_file`.
# - CMAKE_FIND_ROOT_PATH_MODE_PACKAGE influences `find_package`.
#
# Valid values:
# - NEVER	`CMAKE_FIND_ROOT_PATH` will be ignored, thus only searching the host system.
# - ONLY	Only paths within target environment (`CMAKE_FIND_ROOT_PATH`) are searched.
# - BOTH	Both target (first) and host (second) environments are searched.
#

set(CMAKE_FIND_ROOT_PATH_MODE_PROGRAM NEVER)
set(CMAKE_FIND_ROOT_PATH_MODE_LIBRARY ONLY)
set(CMAKE_FIND_ROOT_PATH_MODE_INCLUDE ONLY)
set(CMAKE_FIND_ROOT_PATH_MODE_PACKAGE ONLY)

#
# Find the toolchain.
#

execute_process(
	COMMAND
		"${CMAKE_C_COMPILER}" -print-sysroot
	OUTPUT_VARIABLE
		CMAKE_SYSROOT
	RESULT_VARIABLE
		armgcc_sysroot_result
	OUTPUT_STRIP_TRAILING_WHITESPACE
	ERROR_QUIET
)
if(NOT armgcc_sysroot_result EQUAL 0 OR NOT CMAKE_SYSROOT)
	message(FATAL_ERROR
		"arm-none-eabi-gcc: failed to query the sysroot via '${CMAKE_C_COMPILER}'. "
		"Is the ARM embedded toolchain installed and available on the PATH?")
endif()
set(CMAKE_FIND_ROOT_PATH "${CMAKE_SYSROOT}")

execute_process(
	COMMAND
		"${CMAKE_C_COMPILER}" ${ARM_API} -print-multi-directory
	OUTPUT_VARIABLE
		armgcc_multi_directory
	RESULT_VARIABLE
		armgcc_multi_directory_result
	OUTPUT_STRIP_TRAILING_WHITESPACE
	ERROR_QUIET
)
if(NOT armgcc_multi_directory_result EQUAL 0)
	message(FATAL_ERROR
		"arm-none-eabi-gcc: failed to query the multilib directory via '${CMAKE_C_COMPILER}'.")
endif()

execute_process(
	COMMAND
		"${CMAKE_C_COMPILER}" -dumpfullversion
	OUTPUT_VARIABLE
		armgcc_full_version
	RESULT_VARIABLE
		armgcc_full_version_result
	OUTPUT_STRIP_TRAILING_WHITESPACE
	ERROR_QUIET
)
if(NOT armgcc_full_version_result EQUAL 0)
	message(FATAL_ERROR
		"arm-none-eabi-gcc: failed to query the version via '${CMAKE_C_COMPILER}'.")
endif()

set(ARMGCC_INCLUDE_DIR "${CMAKE_SYSROOT}/include/c++/${armgcc_full_version}/")
set(ARMGCC_MULTILIB_INCLUDE_DIR
	"${CMAKE_SYSROOT}/include/c++/${armgcc_full_version}/arm-none-eabi/${armgcc_multi_directory}")

#
# Tell CMake to build libraries when detecting functionality as target executables
# cannot be executed on the host environment.
#

set(CMAKE_TRY_COMPILE_TARGET_TYPE STATIC_LIBRARY)
