#
# This Source Code Form is subject to the terms of the Mozilla Public
# License, v. 2.0. If a copy of the MPL was not distributed with this
# file, You can obtain one at https://mozilla.org/MPL/2.0/.
#
# SPDX-FileCopyrightText: 2025-2026 René Moll
# SPDX-License-Identifier: MPL-2.0
#

#
# bob_firmware_image(<TARGET>
#     [LINKER_SCRIPTS <LINKER_SCRIPT>...])
#
# Configure the '<TARGET>' to generate outputs for embedded targets.
#
# Args:
#   TARGET: The target to configure the compiler for.
#   LINKER_SCRIPTS: List of linker scripts to use when linking the target.
#
function(bob_firmware_image TARGET)
	set(parse_multi_value_options
		LINKER_SCRIPTS
	)
	cmake_parse_arguments(PARSE_ARGV 1 arg
		"" "" "${parse_multi_value_options}"
	)

	if(NOT TARGET ${TARGET})
		bob_error("target `${TARGET}` does not exist.")
	endif()

	#
	# Verify the required tools are available.
	#

	if(NOT CMAKE_OBJCOPY)
		bob_error("`objcopy` was not found, cannot generate firmware images for '${TARGET}'.")
	endif()
	if(NOT CMAKE_OBJDUMP)
		bob_error("`objdump` was not found, cannot generate disassembly for '${TARGET}'.")
	endif()
	if(NOT TOOLCHAIN_SIZE)
		bob_error("`TOOLCHAIN_SIZE` is not defined, cannot generate size reports for '${TARGET}'.")
	endif()

	#
	# Configure the linker.
	#

	target_link_options(${TARGET}
		PRIVATE
			LINKER:--print-memory-usage
			LINKER:-Map=$<TARGET_FILE:${TARGET}>.map
	)

	set_target_properties(${TARGET}
		PROPERTIES
			SUFFIX .elf
	)

	if(arg_LINKER_SCRIPTS)
		foreach(LDFILE ${arg_LINKER_SCRIPTS})
			target_link_options(${TARGET}
				PRIVATE
					LINKER:-T${LDFILE}
			)
		endforeach()

		set_target_properties(${TARGET}
			PROPERTIES
				LINK_DEPENDS "${arg_LINKER_SCRIPTS}"
		)
	endif()

	#
	# Generate the firmware images and size reports.
	# Note: `VERBATIM` is not used as the commands rely on piping output
	#       to write the report files.
	#
	set(output_name "$<TARGET_NAME:${TARGET}>")
	add_custom_command(
		TARGET ${TARGET}
		POST_BUILD
		COMMAND
			${CMAKE_OBJCOPY} -O ihex $<TARGET_FILE:${TARGET}> ${output_name}.hex
		COMMAND
			${CMAKE_OBJCOPY} -I elf32-littlearm -O binary $<TARGET_FILE:${TARGET}> ${output_name}.bin
		COMMAND
			${TOOLCHAIN_SIZE} --format=berkeley $<TARGET_FILE:${TARGET}> > ${output_name}.bsz
		COMMAND
			${TOOLCHAIN_SIZE} --format=sysv -x $<TARGET_FILE:${TARGET}> > ${output_name}.ssz
		COMMAND
			${CMAKE_OBJDUMP} -d -S $<TARGET_FILE:${TARGET}> > ${output_name}.dasm
		BYPRODUCTS
			${output_name}.hex
			${output_name}.bin
			${output_name}.bsz
			${output_name}.ssz
			${output_name}.dasm
		COMMENT "Generating firmware images and size reports for ${TARGET}"
	)
endfunction()
