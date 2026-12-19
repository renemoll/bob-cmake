# bob-cmake

Accompanying project for [bob](https://github.com/renemoll/bob).

## CMake version

This project requires CMake version 3.21 or higher.

## Intention

This project provides (common) CMake logic for building C++ projects for both embedded and PC targets.

## Features

 - Program language support: C and C++;
 - Compiler support: GCC and Clang;
 - Target support: native and ARM Cortex-M4/7;
 - Support for code coverage generation;
 - Support for building with sanitizers.

## Limitations

* Cross-compiling only supports the `arm-none-eabi-gcc` toolchain.

## Usage

Bob is intended to be included into your CMake project via `include(bob)`, for there
a single function can be used: `bob_configure_target()`:

```cmake
bob_configure_target(<TARGET>
    [ENABLE_STRICT_WARNINGS <ON|OFF>]
    [ENABLE_CLANG_TIDY <ON|OFF>]
    [ENABLE_CPPCHECK <ON|OFF>]
    [ENABLE_FLAWFINDER <ON|OFF>]
    [ENABLE_ADDRESS_SANITIZER <ON|OFF>]
    [ENABLE_LEAK_SANITIZER <ON|OFF>]
    [ENABLE_UNDEFINED_BEHAVIOUR_SANITIZER <ON|OFF>]
    [ENABLE_THREAD_SANITIZER <ON|OFF>])
```

Do note that there are several global options that can affect the behaviour of `bob_configure_target()`:

- `BOB_CPPCHECK` (default: `On`) - Enable/disable using `cppcheck` for static analysis.
- `BOB_CLANG_TIDY` (default: `On`) - Enable/disable using `clang-tidy` for static analysis.
- `BOB_FLAWFINDER` (default: `On`) - Enable/disable using `flawfinder` for static analysis.
- `BOB_CLANG_WARN_EVERYTHING` (default: `Off`) - Enable/disable including `-Weverything` for Clang.
- `BOB_STRICT_WARNINGS` (default: `On`) - Enable/disable strict compiler warnings.
- `BOB_COVERAGE` (default: `Off`) - Enable/disable code coverage generation.
- `BOB_VERBOSE` (default: `Off`) - Enable/disable verbose output from Bob.
- `BOB_THREAD_SANITIZER` (default: `Off`) - Enable/disable using the Thread Sanitizer.

The following options are default `On`, unless cross-compiling:

- `BOB_ADDRESS_SANITIZER` (default: `On`) - Enable/disable using the Address Sanitizer.
- `BOB_LEAK_SANITIZER` (default: `On`) - Enable/disable using the Leak Sanitizer.
- `BOB_UNDEFINED_BEHAVIOUR_SANITIZER` (default: `On`) - Enable/disable using the Undefined Behaviour Sanitizer.

## Development

This project uses `cmake-lint` for linting, run:

```bash
cmake-lint */*.cmake *.cmake
```


## Future

 - cross-compile support with Clang
