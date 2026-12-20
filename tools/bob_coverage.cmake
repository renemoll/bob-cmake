#
# This Source Code Form is subject to the terms of the Mozilla Public
# License, v. 2.0. If a copy of the MPL was not distributed with this
# file, You can obtain one at https://mozilla.org/MPL/2.0/.
#
# SPDX-FileCopyrightText: 2025-2026 René Moll
# SPDX-License-Identifier: MPL-2.0
#

#
# CMake module to generate code coverage reports
#
# To generate a report:
# 1. Enable BOB_COVERAGE
# 2. Configure targets with `bob_configure_target` — this applies the
#    instrumentation to those targets only, leaving other (third-party)
#    targets untouched.
# 3. Call `bob_generate_coverage_report` with a unit-test runner.
#

#
# Options
#

option(BOB_COVERAGE "Enable code coverage target creation" Off)

#
# Local variables
#

if(BOB_COVERAGE)
	if(BOB_COMPILER_CLANG)
		#
		# Following the instructions from: https://clang.llvm.org/docs/SourceBasedCodeCoverage.html
		#

		set(BOB_COVERAGE_COMPILE_OPTIONS
			-O0							# Disable optimizations when generating test-coverage
			-fno-elide-constructors
			-fprofile-instr-generate	# Instrument code to collect execution counts (default.profraw)
			-fcoverage-mapping			# Generate coverage mapping to enable code coverage analysis
			-fcoverage-mcdc				# Modified Condition/Decision Coverage (MC/DC)
		)
		set(BOB_COVERAGE_LINK_OPTIONS
			-fprofile-instr-generate	# Instrument code to collect execution counts (default.profraw)
			-fcoverage-mapping			# Generate coverage mapping to enable code coverage analysis
		)
	elseif(BOB_COMPILER_GCC)
		#
		# Based on: https://gcovr.com/en/stable/guide/compiling.html
		#

		set(BOB_COVERAGE_COMPILE_OPTIONS
			-O0							# Disable optimizations when generating test-coverage
			-fno-elide-constructors
			--coverage					# Synonym for -fprofile-arcs -ftest-coverage & -lgcov
			# -fprofile-arcs			# Instrument code to produce gcov data files (*.gcda)
			# -ftest-coverage			# Produce gcov notes files (*.gcno)
			-fprofile-abs-path			# Use absolute instead of relative paths
		)
		set(BOB_COVERAGE_LINK_OPTIONS
			--coverage
		)
	else()
		bob_error("unsupported compiler")
	endif()
endif()

#
# bob_configure_coverage(<TARGET>)
#
# Apply code coverage instrumentation to the given `<TARGET>`.
#
function(bob_configure_coverage TARGET)
	if(NOT BOB_COVERAGE)
		return()
	endif()

	if(NOT TARGET ${TARGET})
		bob_error("target `${TARGET}` does not exist.")
	endif()

	get_target_property(target_type ${TARGET} TYPE)
	if(target_type STREQUAL "INTERFACE_LIBRARY")
		return()
	endif()

	target_compile_options(${TARGET}
		PRIVATE
			${BOB_COVERAGE_COMPILE_OPTIONS}
	)

	# Static libraries are archived, not linked; their link options are ignored.
	if(NOT target_type STREQUAL "STATIC_LIBRARY")
		target_link_options(${TARGET}
			PRIVATE
				${BOB_COVERAGE_LINK_OPTIONS}
		)
	endif()
endfunction()

#
# bob_generate_coverage_report(
#     TARGET_NAME <TARGET>
#     RUNNER <RUNNER>)
#
# Generate a coverage report.
#
# Args:
#   TARGET_NAME: name of the coverage target and its report.
#   RUNNER: executable target to run the tests.
#
function(bob_generate_coverage_report)
	if(NOT BOB_COVERAGE)
		return()
	endif()

	set(parse_one_value_options
		TARGET_NAME
		RUNNER
	)
	cmake_parse_arguments(PARSE_ARGV 0 arg
		"" "${parse_one_value_options}" ""
	)

	if(NOT arg_TARGET_NAME OR NOT arg_RUNNER)
		bob_error("`bob_generate_coverage_report` requires both `TARGET_NAME` and `RUNNER`.")
	endif()
	if(TARGET ${arg_TARGET_NAME})
		bob_error("a target named `${arg_TARGET_NAME}` already exists, choose a unique coverage report name.")
	endif()

	set(output_folder "${PROJECT_BINARY_DIR}/coverage_${arg_TARGET_NAME}")
	bob_info("generating coverage report in: ${output_folder}")

	if(BOB_COMPILER_CLANG)
		bob_info("generating llvm coverage report.")

		find_program(LLVM_PROFDATA_EXE NAMES llvm-profdata)
		if(NOT LLVM_PROFDATA_EXE)
			bob_error("llvm-profdata not found, cannot generate coverage report")
		endif()

		find_program(LLVM_COV_EXE NAMES llvm-cov)
		if(NOT LLVM_COV_EXE)
			bob_error("llvm-cov not found, cannot generate coverage report")
		endif()

		add_custom_target(${arg_TARGET_NAME}
			COMMAND ${CMAKE_COMMAND} -E env LLVM_PROFILE_FILE="${arg_TARGET_NAME}.profraw" $<TARGET_FILE:${arg_RUNNER}>
			COMMAND ${CMAKE_COMMAND} -E make_directory ${output_folder}
			COMMAND ${LLVM_PROFDATA_EXE} merge -sparse "${arg_TARGET_NAME}.profraw" -o "${arg_TARGET_NAME}.profdata"
			COMMAND ${LLVM_COV_EXE} show
					-ignore-filename-regex=".*[/\\]test[/\\].*"
					-show-mcdc
					-show-line-counts-or-regions
					-format=html
					-instr-profile="${arg_TARGET_NAME}.profdata"
					$<TARGET_FILE:${arg_RUNNER}>
					> "${output_folder}/index.html"
			COMMAND ${LLVM_COV_EXE} report
					-ignore-filename-regex=".*[/\\]test[/\\].*"
					-show-mcdc-summary
					-instr-profile="${arg_TARGET_NAME}.profdata"
					$<TARGET_FILE:${arg_RUNNER}>
					> "${output_folder}/report.txt"
			COMMAND ${LLVM_COV_EXE} export
					-format=lcov
					-instr-profile="${arg_TARGET_NAME}.profdata"
					$<TARGET_FILE:${arg_RUNNER}>
					> "${output_folder}/coverage.lcov"
			WORKING_DIRECTORY ${PROJECT_BINARY_DIR}
			DEPENDS ${arg_RUNNER}
			COMMENT "Generating coverage report for ${arg_RUNNER}"
		)
	elseif(BOB_COMPILER_GCC)
		bob_info("generating gcov coverage report.")

		find_program(GCOVR_EXE NAMES gcovr)
		if(NOT GCOVR_EXE)
			bob_error("gcovr not found, cannot generate coverage report")
		endif()

		add_custom_target(${arg_TARGET_NAME}
			COMMAND ${arg_RUNNER}
			COMMAND ${CMAKE_COMMAND} -E make_directory ${output_folder}
			COMMAND ${GCOVR_EXE} -r ${PROJECT_SOURCE_DIR}
					--html-details
					--output "${output_folder}/index.html"
			COMMAND ${GCOVR_EXE} -r ${PROJECT_SOURCE_DIR}
					--cobertura-pretty
					--cobertura "${output_folder}/cobertura.xml"
			COMMAND ${GCOVR_EXE} -r ${PROJECT_SOURCE_DIR}
			WORKING_DIRECTORY ${PROJECT_BINARY_DIR}
			DEPENDS ${arg_RUNNER}
			COMMENT "Generating coverage report for ${arg_RUNNER}"
		)
	else()
		bob_error("unsupported compiler")
	endif()
endfunction()
