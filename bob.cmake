#
# This Source Code Form is subject to the terms of the Mozilla Public
# License, v. 2.0. If a copy of the MPL was not distributed with this
# file, You can obtain one at https://mozilla.org/MPL/2.0/.
#
# SPDX-FileCopyrightText: 2025-2026 René Moll
# SPDX-License-Identifier: MPL-2.0
#

#
# Meet Bob: my collection of build tools
#

include_guard(GLOBAL)

#
# Options
#

option(BOB_VERBOSE "Enable verbose output" Off)

#
# bob_debug(<MESSAGE>)
#
# Prints the debug `<MESSAGE>` if BOB_VERBOSE is enabled.
#
function(bob_debug)
	if(BOB_VERBOSE)
		message(STATUS "[BOB] Debug: ${ARGN}")
	endif()
endfunction()

#
# bob_info(<MESSAGE>)
#
# Prints an informational `<MESSAGE>`.
#
function(bob_info)
	message(STATUS "[BOB] Info: ${ARGN}")
endfunction()

#
# bob_error(<MESSAGE>)
#
# Prints an error `<MESSAGE>` and stops the build.
#
function(bob_error)
	message(FATAL_ERROR "[BOB] Error: ${ARGN}")
endfunction()

#
# Ensure an out of source build folder.
#
function(_ensure_out_of_source_build)
	get_filename_component(srcdir "${CMAKE_SOURCE_DIR}" REALPATH)
	get_filename_component(bindir "${CMAKE_BINARY_DIR}" REALPATH)

	if("${srcdir}" STREQUAL "${bindir}")
		bob_error("in-source build detected.")
	endif()
endfunction()
_ensure_out_of_source_build()

#
# Generate compile_commands.json for Clang based tools.
# Note: this does not require a clang based toolchain.
#

set(CMAKE_EXPORT_COMPILE_COMMANDS On)

#
# Ensure a build configuration.
#

if(NOT CMAKE_BUILD_TYPE AND NOT CMAKE_CONFIGURATION_TYPES)
	bob_info("no build type selected, defaulting to 'Release'.")
	set(CMAKE_BUILD_TYPE "Release" CACHE STRING "Build configuration" FORCE)
endif()

bob_info("CMAKE_BUILD_TYPE is `${CMAKE_BUILD_TYPE}`, CMAKE_CONFIGURATION_TYPES is `${CMAKE_CONFIGURATION_TYPES}`.")

#
# Includes
#

list(APPEND CMAKE_MODULE_PATH
	"${CMAKE_CURRENT_LIST_DIR}/compiler"
	"${CMAKE_CURRENT_LIST_DIR}/runtime_analysis"
	"${CMAKE_CURRENT_LIST_DIR}/static_analysis"
	"${CMAKE_CURRENT_LIST_DIR}/tools"
)

include(bob_compiler)
include(bob_compiler_warnings)
include(bob_firmware_image)
include(bob_sanitizers)
include(bob_clang_tidy)
include(bob_cppcheck)
include(bob_flawfinder)
include(bob_coverage)

#
# Generate headers
#

if(NOT BOB_USER_VERSION_HEADER)
	set(BOB_USER_VERSION_HEADER "${CMAKE_CURRENT_LIST_DIR}/templates/version.hpp.in")
endif()
bob_info("generating version header from template: ${BOB_USER_VERSION_HEADER}")
configure_file(${BOB_USER_VERSION_HEADER} include/${PROJECT_NAME}/bob_version.hpp ESCAPE_QUOTES)

if(NOT BOB_USER_CONFIG_HEADER)
	set(BOB_USER_CONFIG_HEADER "${CMAKE_CURRENT_LIST_DIR}/templates/config_options.hpp.in")
endif()
bob_info("generating config header from template: ${BOB_USER_CONFIG_HEADER}")
configure_file(${BOB_USER_CONFIG_HEADER} include/${PROJECT_NAME}/bob_config_options.hpp)

# Add target for generated headers
add_library(bob_generated_headers INTERFACE)
add_library(bob::headers ALIAS bob_generated_headers)
target_include_directories(bob_generated_headers
	INTERFACE
		${CMAKE_CURRENT_BINARY_DIR}/include
)

#
# _collect_files(<TARGET> <PROPERTY> <OUTPUT>)
#
# Append the files of the given target `<PROPERTY>` to `<OUTPUT>`, converted
# to absolute paths.
#
function(_collect_files TARGET PROPERTY_NAME OUTPUT)
	set(COLLECTED "")
	get_target_property(files ${TARGET} ${PROPERTY_NAME})
	if(files)
		foreach(FILE_PATH IN LISTS files)
			get_filename_component(FILE_PATH "${FILE_PATH}" ABSOLUTE BASE_DIR "${CMAKE_CURRENT_SOURCE_DIR}")
			list(APPEND COLLECTED "${FILE_PATH}")
		endforeach()
	endif()
	set(${OUTPUT} "${COLLECTED}" PARENT_SCOPE)
endfunction()

#
# _collect_target_files(<TARGET> <OUTPUT>)
#
# Collect all files of the given `<TARGET>`.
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
# _check_keyword_values(<KEYWORDS> <ARGS>)
#
# Ensures each one-value keyword in `<ARGS>` is followed by a value. A keyword
# without a value would otherwise silently fall back to its default.
#
# Args:
#   KEYWORDS: The one-value keywords.
#   ARGS: The raw arguments.
#
function(_check_keyword_values KEYWORDS ARGS)
	set(index 0)
	list(LENGTH ARGS arg_count)
	while(index LESS arg_count)
		list(GET ARGS ${index} argument)
		math(EXPR index_next "${index} + 1")
		if(argument IN_LIST KEYWORDS)
			if(index_next EQUAL arg_count)
				bob_error("option `${argument}` was given without a value (e.g. `${argument} ON`).")
			endif()

			list(GET ARGS ${index_next} next)
			if(next IN_LIST KEYWORDS)
				bob_error("option `${argument}` was given without a value (e.g. `${argument} ON`).")
			endif()
		endif()
		set(index ${index_next})
	endwhile()
endfunction()

#
# _resolve_overrides(<PREFIX> <KEYWORDS>)
#
# For each parsed `<KEYWORD>` not set by the caller, fall back to the
# corresponding cache variable `BOB_<KEYWORD without ENABLE_ prefix>`
# (e.g. `ENABLE_CPPCHECK` falls back to `BOB_CPPCHECK`).
#
# Args:
#   PREFIX: Prefix of the parsed variables (e.g. `arg_`).
#   KEYWORDS: List of one-value keywords as parsed by `cmake_parse_arguments`.
#
function(_resolve_overrides PREFIX KEYWORDS)
	foreach(KEYWORD IN LISTS KEYWORDS)
		string(REGEX REPLACE "^ENABLE_" "" option_name "${KEYWORD}")
		if(NOT DEFINED ${PREFIX}${KEYWORD})
			set(${PREFIX}${KEYWORD} "${BOB_${option_name}}")
		endif()
		set(${PREFIX}${KEYWORD} "${${PREFIX}${KEYWORD}}" PARENT_SCOPE)
	endforeach()
endfunction()

#
# bob_configure_target(<TARGET>
#     [ENABLE_STRICT_WARNINGS <ON|OFF>]
#     [ENABLE_CLANG_TIDY <ON|OFF>]
#     [ENABLE_CPPCHECK <ON|OFF>]
#     [ENABLE_FLAWFINDER <ON|OFF>]
#     [ENABLE_ADDRESS_SANITIZER <ON|OFF>]
#     [ENABLE_LEAK_SANITIZER <ON|OFF>]
#     [ENABLE_UNDEFINED_BEHAVIOUR_SANITIZER <ON|OFF>]
#     [ENABLE_THREAD_SANITIZER <ON|OFF>])
#
# Configure the given `<TARGET>` with the specified options.
# Each option falls back to its `BOB_<KEYWORD>` cache variable when omitted.
# Unknown options and options without a value are rejected.
#
# Args:
#   TARGET: The target to configure.
#   ENABLE_STRICT_WARNINGS: Enable strict compiler warnings for this target.
#   ENABLE_CLANG_TIDY: Enable `clang-tidy` for this target.
#   ENABLE_CPPCHECK: Enable `cppcheck` for this target.
#   ENABLE_FLAWFINDER: Enable `flawfinder` for this target.
#   ENABLE_ADDRESS_SANITIZER: Enable the address sanitizer for this target.
#   ENABLE_LEAK_SANITIZER: Enable the leak sanitizer for this target.
#   ENABLE_UNDEFINED_BEHAVIOUR_SANITIZER: Enable the undefined behaviour sanitizer for this target.
#   ENABLE_THREAD_SANITIZER: Enable the thread sanitizer for this target.
#
function(bob_configure_target TARGET)
	set(parse_one_value_options
		# Compiler options
		ENABLE_STRICT_WARNINGS
		# Runtime analysis options
		ENABLE_ADDRESS_SANITIZER
		ENABLE_LEAK_SANITIZER
		ENABLE_UNDEFINED_BEHAVIOUR_SANITIZER
		ENABLE_THREAD_SANITIZER
		# Static analysis options
		ENABLE_CLANG_TIDY
		ENABLE_CPPCHECK
		ENABLE_FLAWFINDER
	)
	cmake_parse_arguments(PARSE_ARGV 1 arg
		"" "${parse_one_value_options}" ""
	)
	if(arg_UNPARSED_ARGUMENTS)
		bob_error("unknown option(s) for `bob_configure_target`: ${arg_UNPARSED_ARGUMENTS}.")
	endif()
	_check_keyword_values("${parse_one_value_options}" "${ARGN}")
	_resolve_overrides(arg_ "${parse_one_value_options}")

	if(NOT TARGET ${TARGET})
		bob_error("target `${TARGET}` does not exist.")
	endif()

	bob_debug("ENABLE_STRICT_WARNINGS: ${arg_ENABLE_STRICT_WARNINGS}")
	if(arg_ENABLE_STRICT_WARNINGS)
		bob_configure_compiler_warnings(${TARGET})
	endif()

	bob_debug("ENABLE_CLANG_TIDY: ${arg_ENABLE_CLANG_TIDY}")
	if(arg_ENABLE_CLANG_TIDY)
		bob_configure_clang_tidy(${TARGET})
	endif()

	bob_debug("ENABLE_CPPCHECK: ${arg_ENABLE_CPPCHECK}")
	if(arg_ENABLE_CPPCHECK)
		bob_configure_cppcheck(${TARGET})
	endif()

	bob_debug("ENABLE_FLAWFINDER: ${arg_ENABLE_FLAWFINDER}")
	if(arg_ENABLE_FLAWFINDER)
		bob_configure_flawfinder(${TARGET})
	endif()

	if(arg_ENABLE_ADDRESS_SANITIZER OR arg_ENABLE_LEAK_SANITIZER
			OR arg_ENABLE_UNDEFINED_BEHAVIOUR_SANITIZER OR arg_ENABLE_THREAD_SANITIZER)
		bob_configure_sanitizers(${TARGET}
			ENABLE_ADDRESS_SANITIZER ${arg_ENABLE_ADDRESS_SANITIZER}
			ENABLE_LEAK_SANITIZER ${arg_ENABLE_LEAK_SANITIZER}
			ENABLE_UNDEFINED_BEHAVIOUR_SANITIZER ${arg_ENABLE_UNDEFINED_BEHAVIOUR_SANITIZER}
			ENABLE_THREAD_SANITIZER ${arg_ENABLE_THREAD_SANITIZER}
		)
	endif()

	bob_configure_coverage(${TARGET})

	#
	# Link the generated headers. For interface targets the include path has
	# to propagate to the consumers, hence the scope differs.
	#

	get_target_property(target_type ${TARGET} TYPE)
	if(target_type STREQUAL "INTERFACE_LIBRARY")
		set(headers_scope INTERFACE)
	else()
		set(headers_scope PRIVATE)
	endif()
	target_link_libraries(${TARGET}
		${headers_scope}
			$<BUILD_INTERFACE:bob::headers>
	)
endfunction()
