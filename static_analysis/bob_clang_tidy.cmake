#
# This Source Code Form is subject to the terms of the Mozilla Public
# License, v. 2.0. If a copy of the MPL was not distributed with this
# file, You can obtain one at https://mozilla.org/MPL/2.0/.
#
# SPDX-FileCopyrightText: 2025-2026 René Moll
# SPDX-License-Identifier: MPL-2.0
#

#
# Options
#

option(BOB_CLANG_TIDY "Enable `clang-tidy`" On)

#
# Local variables
#

if(BOB_CLANG_TIDY)
	set(BOB_CLANG_TIDY_OPTIONS
		"-p" "${CMAKE_BINARY_DIR}"
		"--header-filter=^${PROJECT_SOURCE_DIR}/(?!build/).*"
	)

	# Use the project's `.clang-tidy` configuration if it exists.
	if(EXISTS "${PROJECT_SOURCE_DIR}/.clang-tidy")
		list(APPEND BOB_CLANG_TIDY_OPTIONS
			"--config-file=${PROJECT_SOURCE_DIR}/.clang-tidy"
		)
	endif()

	if(CMAKE_CROSSCOMPILING)
		# Cross-compilation requires additional arguments for clang-tidy.
		if(NOT CMAKE_SYSROOT OR NOT ARMGCC_INCLUDE_DIR OR NOT ARMGCC_MULTILIB_INCLUDE_DIR)
			bob_error("cross-compiling with `clang-tidy` requires `CMAKE_SYSROOT`, `ARMGCC_INCLUDE_DIR` "
				"and `ARMGCC_MULTILIB_INCLUDE_DIR` to be set.")
		endif()

		list(APPEND BOB_CLANG_TIDY_OPTIONS
			"--extra-arg-before=--target=arm-none-eabi"
			"--extra-arg=--sysroot=${CMAKE_SYSROOT}"
			"--extra-arg=-stdlib=libstdc++"
			"--extra-arg=-isystem${ARMGCC_INCLUDE_DIR}"
			"--extra-arg=-isystem${ARMGCC_MULTILIB_INCLUDE_DIR}"
		)
	endif()

endif()

#
# bob_configure_clang_tidy(<TARGET>)
#
# Create a custom target for running `clang-tidy` on the specified target.
#
# Args:
#   TARGET: The target to run `clang-tidy` on.
#
function(bob_configure_clang_tidy TARGET)
	if(NOT BOB_CLANG_TIDY)
		return()
	endif()

	if(BOB_COVERAGE AND BOB_COMPILER_GCC)
		# Disabling clang-tidy during GCC code coverage run as GCC uses specific
		# flags that are incompatible with clang.
		bob_info("disabling `clang-tidy` due to GCC code coverage generation.")
		return()
	endif()

	if(NOT TARGET ${TARGET})
		bob_error("target `${TARGET}` does not exist.")
	endif()

	find_program(CLANG_TIDY_EXE NAMES clang-tidy)
	if(NOT CLANG_TIDY_EXE)
		bob_error("request for `clang-tidy` failed as the executable could not be found.")
	endif()

	set(target_clang_tidy "${TARGET}_clang_tidy")
	if(TARGET ${target_clang_tidy})
		bob_error("a target named `${target_clang_tidy}` already exists, choose a unique target name.")
	endif()

	_collect_target_files(${TARGET} files_to_check)
	if(NOT files_to_check)
		bob_info("no C/C++ files found for target `${TARGET}`, skipping `clang-tidy`.")
		return()
	endif()

	add_custom_target(${target_clang_tidy}
		COMMAND
			${CLANG_TIDY_EXE} ${BOB_CLANG_TIDY_OPTIONS} ${files_to_check}
			--extra-arg=-Wno-error
			--extra-arg=-Wno-unknown-warning-option
			--extra-arg=-Wno-error=unused-command-line-argument
		WORKING_DIRECTORY
			"${CMAKE_CURRENT_SOURCE_DIR}"
		COMMENT
			"Running clang-tidy for target '${TARGET}'"
		VERBATIM
	)
	add_dependencies(${TARGET} ${target_clang_tidy})

	bob_info("enabling `clang-tidy` for '${TARGET}'.")
endfunction()
