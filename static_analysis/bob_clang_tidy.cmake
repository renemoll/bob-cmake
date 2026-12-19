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
# _collect_files(<TARGET> <PROPERTY> <OUTPUT>)
#
# Append the files of the given target `<PROPERTY>` to `<OUTPUT>`, converted
# to absolute paths.
#
function(_collect_files TARGET PROPERTY_NAME OUTPUT)
	get_target_property(files ${TARGET} ${PROPERTY_NAME})
	if(files)
		foreach(FILE_PATH IN LISTS files)
			get_filename_component(FILE_PATH "${FILE_PATH}" ABSOLUTE BASE_DIR "${CMAKE_CURRENT_SOURCE_DIR}")
			list(APPEND COLLECTED "${COLLECTED}" "${FILE_PATH}")
		endforeach()
	endif()
	set(${OUTPUT} "${COLLECTED}" PARENT_SCOPE)
endfunction()

#
# _collect_target_files(<TARGET> <OUTPUT>)
#
# Collect all files to run through `clang-tidy` for the given `<TARGET>`.
#
function(_collect_target_files TARGET OUTPUT)
	set(files "")
	foreach(PROP IN ITEMS SOURCES INTERFACE_SOURCES HEADERS)
		_collect_files(${TARGET} ${PROP} collected)
		list(APPEND files ${collected})
	endforeach()

	set(set_names "")
	foreach(PROP IN ITEMS HEADER_SETS INTERFACE_HEADER_SETS)
		get_target_property(PROP_VALUE ${TARGET} ${PROP})
		if(PROP_VALUE)
			list(APPEND set_names ${PROP_VALUE})
		endif()
	endforeach()
	list(REMOVE_DUPLICATES set_names)

	foreach(SET_NAME IN LISTS set_names)
		_collect_files(${TARGET} "HEADER_SET_${SET_NAME}" collected)
		list(APPEND files ${collected})
	endforeach()

	list(FILTER files INCLUDE REGEX "\\.(c|cc|cpp|h|hpp)$")
	list(REMOVE_DUPLICATES files)

	set(${OUTPUT} "${files}" PARENT_SCOPE)
endfunction()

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
		bob_info("disabling `clang-tidy` due to GCC code coverage generation.")
		return()
	endif()

	find_program(CLANG_TIDY_EXE NAMES clang-tidy)
	if(NOT CLANG_TIDY_EXE)
		bob_error("request for `clang-tidy` failed as the executable could not be found.")
	endif()

	set(target_clang_tidy "${TARGET}_clang_tidy")
	if(TARGET ${target_clang_tidy})
		bob_error("a target named `${target_clang_tidy}` already exists, choose a unique target name.")
	endif()

	#
	# Collect the files to check.
	#

	_collect_target_files(${TARGET} files_to_check)
	if(NOT files_to_check)
		bob_info("no C/C++ files found for target `${TARGET}`, skipping `clang-tidy`.")
		return()
	endif()

	#
	# Base arguments.
	#

	set(options
		"-p" "${CMAKE_BINARY_DIR}"
		"--header-filter=^${PROJECT_SOURCE_DIR}/.*"
	)

	# Use the project's `.clang-tidy` configuration if it exists.
	if(EXISTS "${PROJECT_SOURCE_DIR}/.clang-tidy")
		list(APPEND options
			"--config-file=${PROJECT_SOURCE_DIR}/.clang-tidy"
		)
	endif()

	if(CMAKE_CROSSCOMPILING)
		#
		# Cross-compilation requires additional arguments for clang-tidy.
		#
		if(NOT CMAKE_SYSROOT OR NOT ARMGCC_INCLUDE_DIR OR NOT ARMGCC_MULTILIB_INCLUDE_DIR)
			bob_error("cross-compiling with `clang-tidy` requires `CMAKE_SYSROOT`, `ARMGCC_INCLUDE_DIR` "
				"and `ARMGCC_MULTILIB_INCLUDE_DIR` to be set.")
		endif()

		list(APPEND options
			"--extra-arg-before=--target=arm-none-eabi"
			"--extra-arg=--sysroot=${CMAKE_SYSROOT}"
			"--extra-arg=-stdlib=libstdc++"
			"--extra-arg=-isystem${ARMGCC_INCLUDE_DIR}"
			"--extra-arg=-isystem${ARMGCC_MULTILIB_INCLUDE_DIR}"
		)
	endif()

	add_custom_target(${target_clang_tidy}
		COMMAND
			${CLANG_TIDY_EXE} ${options} ${files_to_check}
		WORKING_DIRECTORY
			"${CMAKE_CURRENT_SOURCE_DIR}"
		COMMENT
			"Running clang-tidy for target '${TARGET}'"
		VERBATIM
	)
	add_dependencies(${TARGET} ${target_clang_tidy})

	bob_info("enabling `clang-tidy` for '${TARGET}'.")
endfunction()
