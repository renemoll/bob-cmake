#
# This Source Code Form is subject to the terms of the Mozilla Public
# License, v. 2.0. If a copy of the MPL was not distributed with this
# file, You can obtain one at https://mozilla.org/MPL/2.0/.
#
# SPDX-FileCopyrightText: 2025-2026 René Moll
# SPDX-License-Identifier: MPL-2.0
#

#
# Cortex-M specific compiler configuration
#
# Using the `CMAKE_<LANG>_FLAGS_INIT` to set the CMake defaults.
# Note: these variables do not support generator expressions, hence
# language specific flags are set explicitly.
#

string(JOIN " " cortex_m_c_flags ${ARM_API}
	-ffunction-sections			# Place each function into its own section.
	-fdata-sections				# Place each data element into its own section.
)

string(JOIN " " cortex_m_cxx_flags ${cortex_m_c_flags}
	-fno-rtti					# Disable run-time type identification.
	-fno-exceptions				# Disable exception handling.
)

set(CMAKE_C_FLAGS_INIT   "${cortex_m_c_flags}")
set(CMAKE_CXX_FLAGS_INIT "${cortex_m_cxx_flags}")
set(CMAKE_ASM_FLAGS_INIT "${cortex_m_c_flags}")

#
# Linker flags.
#

string(JOIN " " cortex_m_link_flags ${ARM_API}
	--specs=nano.specs			# Use nano variants of the C library.
	-Wl,--gc-sections			# Garbage collection using the unique function and data sections.
	-Wl,--build-id=uuid			# Generate a unique identifier for each build and store it in a
								# specific section (.note.gnu.build-id).
	-Wl,--cref					# Generate a cross reference table in the MAP file, listing symbols
								# and their source file(s).
	-Wl,--no-warn-rwx-segment
)

set(CMAKE_EXE_LINKER_FLAGS_INIT "${cortex_m_link_flags}")

include("${CMAKE_CURRENT_LIST_DIR}/arm-none-eabi-gcc.cmake")
