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
# bob_configure_cppcheck(<TARGET>)
#
# Enable and configure `cppcheck` for the given `<TARGET>`.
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

	bob_info("enabling `cppcheck` for '${TARGET}'.")

	set(options
		"--enable=all"
		"--force"
		"--library=gnu"
		"-i${CMAKE_BINARY_DIR}"
		"--inline-suppr"
	)

	if(EXISTS "${PROJECT_SOURCE_DIR}/.cppcheck_suppressions")
		# Use project's `.cppcheck_suppressions` configuration if it exists.
		list(APPEND options
			"--suppressions-list=${PROJECT_SOURCE_DIR}/.cppcheck_suppressions"
		)
	endif()

	#
	# Use the language standards as configured for the project.
	#

	set(c_args "")
	if(CMAKE_C_STANDARD)
		list(APPEND c_args "--std=c${CMAKE_C_STANDARD}")
	endif()
	list(APPEND c_args ${options})

	set(cxx_args "")
	if(CMAKE_CXX_STANDARD)
		list(APPEND cxx_args "--std=c++${CMAKE_CXX_STANDARD}")
	endif()
	list(APPEND cxx_args ${options})

	set_target_properties(${TARGET}
		PROPERTIES
			C_CPPCHECK "${CPPCHECK_EXE};${c_args}"
			CXX_CPPCHECK "${CPPCHECK_EXE};${cxx_args}"
	)

	# add_custom_target(${TARGET}_cppcheck
	# 	COMMAND ${CPPCHECK_EXE} ${CPPCHECK_OPTIONS} $<TARGET_PROPERTY:${TARGET},SOURCES>
	# 	WORKING_DIRECTORY ${CMAKE_SOURCE_DIR}
	# 	COMMENT "Running cppcheck for target '${TARGET}'"
	# 	VERBATIM
	# )
endfunction()
