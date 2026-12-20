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

option(BOB_CPPCHECK "Enable `cppcheck`" On)

#
# Local variables
#

if(BOB_CPPCHECK)
	set(BOB_CPPCHECK_OPTIONS
		"--enable=all"
		"--force"
		"--library=gnu"
		"-i${CMAKE_BINARY_DIR}"
		"--inline-suppr"
	)

	# Use the project's `.cppcheck_suppressions` configuration if it exists.
	if(EXISTS "${PROJECT_SOURCE_DIR}/.cppcheck_suppressions")
		list(APPEND BOB_CPPCHECK_OPTIONS
			"--suppressions-list=${PROJECT_SOURCE_DIR}/.cppcheck_suppressions"
		)
	endif()
endif()

#
# bob_configure_cppcheck(<TARGET>)
#
# Create a custom target for running `cppcheck` on the specified target.
#
# Args:
#   TARGET: The target to run `cppcheck` on.
#
function(bob_configure_cppcheck TARGET)
	if(NOT BOB_CPPCHECK)
		return()
	endif()

	if(NOT TARGET ${TARGET})
		bob_error("target `${TARGET}` does not exist.")
	endif()

	find_program(CPPCHECK_EXE NAMES cppcheck)
	if(NOT CPPCHECK_EXE)
		bob_error("request for `cppcheck` failed as the executable could not be found.")
	endif()

	set(target_cppcheck "${TARGET}_cppcheck")
	if(TARGET ${target_cppcheck})
		bob_error("a target named `${target_cppcheck}` already exists, choose a unique target name.")
	endif()

	#
	# Collect the files to check and split them per language, so the
	# configured language standards can be passed along.
	#

	_collect_target_files(${TARGET} files_to_check)
	if(NOT files_to_check)
		bob_info("no C/C++ files found for target `${TARGET}`, skipping `cppcheck`.")
		return()
	endif()

	set(c_files "")
	set(cxx_files "")
	foreach(FILE_PATH IN LISTS files_to_check)
		if(FILE_PATH MATCHES "\\.c$")
			list(APPEND c_files "${FILE_PATH}")
		else()
			list(APPEND cxx_files "${FILE_PATH}")
		endif()
	endforeach()

	#
	# Use the language standards as configured for the project.
	#

	set(c_std "")
	if(CMAKE_C_STANDARD)
		set(c_std "--std=c${CMAKE_C_STANDARD}")
	endif()

	set(cxx_std "")
	if(CMAKE_CXX_STANDARD)
		set(cxx_std "--std=c++${CMAKE_CXX_STANDARD}")
	endif()

	# Note: we MAY require two separate commands, depending on the files used.
	set(commands "")
	if(c_files)
		list(APPEND commands COMMAND ${CPPCHECK_EXE} ${BOB_CPPCHECK_OPTIONS} ${c_std} ${c_files})
	endif()
	if(cxx_files)
		list(APPEND commands COMMAND ${CPPCHECK_EXE} ${BOB_CPPCHECK_OPTIONS} ${cxx_std} ${cxx_files})
	endif()

	add_custom_target(${target_cppcheck}
		${commands}
		WORKING_DIRECTORY
			"${CMAKE_CURRENT_SOURCE_DIR}"
		COMMENT
			"Running cppcheck for target '${TARGET}'"
		VERBATIM
	)
	add_dependencies(${TARGET} ${target_cppcheck})

	bob_info("enabling `cppcheck` for '${TARGET}'.")
endfunction()
