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

option(BOB_FLAWFINDER "Enable `flawfinder`" On)

#
# bob_configure_flawfinder(<TARGET>)
#
# Create a custom target for running `flawfinder` on the specified target.
#
# Args:
#   TARGET: The target to run `flawfinder` on.
#
function(bob_configure_flawfinder TARGET)
	if(NOT BOB_FLAWFINDER)
		return()
	endif()

	if(NOT TARGET ${TARGET})
		bob_error("target `${TARGET}` does not exist.")
	endif()

	find_program(FLAWFINDER_EXE NAMES flawfinder)
	if(NOT FLAWFINDER_EXE)
		bob_error("request for `flawfinder` failed as the executable could not be found.")
	endif()

	set(target_flawfinder "${TARGET}_flawfinder")
	if(TARGET ${target_flawfinder})
		bob_error("a target named `${target_flawfinder}` already exists, choose a unique target name.")
	endif()

	#
	# Collect the files to check.
	#

	_collect_target_files(${TARGET} files_to_check)
	if(NOT files_to_check)
		bob_info("no C/C++ files found for target `${TARGET}`, skipping `flawfinder`.")
		return()
	endif()

	add_custom_target(${target_flawfinder}
		COMMAND
			${FLAWFINDER_EXE} ${files_to_check}
		WORKING_DIRECTORY
			"${CMAKE_CURRENT_SOURCE_DIR}"
		COMMENT
			"Running flawfinder for target '${TARGET}'"
		VERBATIM
	)
	add_dependencies(${TARGET} ${target_flawfinder})

	bob_info("enabling `flawfinder` for '${TARGET}'.")
endfunction()
