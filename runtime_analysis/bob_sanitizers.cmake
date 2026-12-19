#
# This Source Code Form is subject to the terms of the Mozilla Public
# License, v. 2.0. If a copy of the MPL was not distributed with this
# file, You can obtain one at https://mozilla.org/MPL/2.0/.
#
# SPDX-FileCopyrightText: 2025 René Moll
# SPDX-License-Identifier: MPL-2.0
#

#
# Options
#
# Sanitizers are enabled by default for native builds and disabled when cross
# compiling. Each sanitizer can be toggled via its own `BOB_*_SANITIZER`
# cache option.
#

if(CMAKE_CROSSCOMPILING)
	set(DEFAULT_SANITIZER_VALUE Off)
else()
	set(DEFAULT_SANITIZER_VALUE On)
endif()

option(BOB_ADDRESS_SANITIZER   				"Enable address sanitizer" ${DEFAULT_SANITIZER_VALUE})
option(BOB_LEAK_SANITIZER  			    	"Enable leak sanitizer" ${DEFAULT_SANITIZER_VALUE})
option(BOB_UNDEFINED_BEHAVIOUR_SANITIZER	"Enable undefined behaviour sanitizer" ${DEFAULT_SANITIZER_VALUE})
# option(BOB_MEMORY_SANITIZER    "Enable memory sanitizer" Off)
option(BOB_THREAD_SANITIZER    				"Enable thread sanitizer" Off)

#
# bob_configure_sanitizers(<TARGET>
#     [ENABLE_ADDRESS_SANITIZER <ON|OFF>]
#     [ENABLE_LEAK_SANITIZER <ON|OFF>]
#     [ENABLE_UNDEFINED_BEHAVIOUR_SANITIZER <ON|OFF>]
#     [ENABLE_THREAD_SANITIZER <ON|OFF>])
#
# Enable compiler sanitizers for the given `<TARGET>`.
#
# Args:
#   TARGET: The target to run sanitizers on.
#   ENABLE_ADDRESS_SANITIZER: Enable the address sanitizer for this target.
#   ENABLE_LEAK_SANITIZER: Enable the leak sanitizer for this target.
#   ENABLE_UNDEFINED_BEHAVIOUR_SANITIZER: Enable the undefined behaviour sanitizer for this target.
#   ENABLE_THREAD_SANITIZER: Enable the thread sanitizer for this target.
#
# Supported sanitizers:
#   - address: AddressSanitizer
#   - leak: LeakSanitizer
#   - undefined: UndefinedBehaviourSanitizer
#   - thread: ThreadSanitizer
#
# Todo:
# - Hardware-assisted AddressSanitizer
#
# Note:
# - MemorySanitizer is not supported, as this requires the complete code base
#   (inc external dependencies such as libc++) to be compiled with it.
#
function(bob_configure_sanitizers TARGET)
	if(BOB_COMPILER_MSVC)
		bob_error("sanitizers are not supported for the MSVC compiler.")
	endif()

	set(parse_one_value_options
		ENABLE_ADDRESS_SANITIZER
		ENABLE_LEAK_SANITIZER
		ENABLE_UNDEFINED_BEHAVIOUR_SANITIZER
		ENABLE_THREAD_SANITIZER
	)
	cmake_parse_arguments(PARSE_ARGV 1 arg
		"" "${parse_one_value_options}" ""
	)

	if(NOT TARGET ${TARGET})
		bob_error("target `${TARGET}` does not exist.")
	endif()

	# Nothing to do for interface targets, we need an executable target to instrument.
	get_target_property(target_type ${TARGET} TYPE)
	if(target_type STREQUAL "INTERFACE_LIBRARY")
		bob_info("skipping sanitizers for interface target '${TARGET}'.")
		return()
	endif()

	#
	# Determine requested sanitizers
	#

	set(sanitizers "")
	if(arg_ENABLE_ADDRESS_SANITIZER)
		list(APPEND sanitizers "address")
	endif()
	if(arg_ENABLE_LEAK_SANITIZER)
		list(APPEND sanitizers "leak")
	endif()
	if(arg_ENABLE_UNDEFINED_BEHAVIOUR_SANITIZER)
		list(APPEND sanitizers "undefined")
	endif()
	if(arg_ENABLE_THREAD_SANITIZER)
		list(APPEND sanitizers "thread")
	endif()

	if(NOT sanitizers)
		return()
	endif()

	#
	# LeakSanitizer is integrated in AddressSanitizer, as such when both are
	# requested, we omit the standalone leak sanitizer.
	#
	if("address" IN_LIST sanitizers AND "leak" IN_LIST sanitizers)
		bob_info("LeakSanitizer is included in AddressSanitizer, omitting the standalone leak sanitizer for '${TARGET}'.")
		list(REMOVE_ITEM sanitizers "leak")
	endif()

	if("thread" IN_LIST sanitizers AND ("address" IN_LIST sanitizers OR "leak" IN_LIST sanitizers))
		bob_error("ThreadSanitizer cannot be combined with AddressSanitizer or LeakSanitizer")
	endif()

	#
	# Update compiler options for this target, unless code coverage is enabled.
	# Code coverage has its own set of compiler options.
	#

	if(NOT BOB_COVERAGE)
		target_compile_options(${TARGET}
			PRIVATE
				-O1						# Recommended for "reasonable performance"
				-fno-omit-frame-pointer	# For better stack traces
				-g						# For file names and line numbers
		)
	endif()

	string(JOIN "," sanitizers_flags ${sanitizers})
	target_compile_options(${TARGET}
		PRIVATE
			-fsanitize=${sanitizers_flags}
	)
	target_link_options(${TARGET}
		PRIVATE
			-fsanitize=${sanitizers_flags}
	)
endfunction()
