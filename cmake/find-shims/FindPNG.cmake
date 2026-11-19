# FindPNG.cmake -- wasm override for the geodot web build.
#
# The built-in CMake FindPNG uses find_path/find_library, which are
# filtered to the Emscripten sysroot once emcmake's toolchain sets
# CMAKE_FIND_ROOT_PATH_MODE_* = ONLY. That makes our hand-rolled static
# prefix (/opt/gdal-wasm) invisible to the standard search, and -DCMAKE_
# PREFIX_PATH is ignored for the same reason.
#
# GDAL passes the correct absolute hints (-DPNG_INCLUDE_DIR,
# -DPNG_LIBRARY). This module honours them directly with EXISTS/file(),
# which are pure filesystem operations and are NOT subject to that filter,
# then exposes the imported target (PNG::PNG) and the *_FOUND variables
# that GDAL's CheckDependentLibraries expect, all without delegating to
# any standard search routine.
#
# Place this directory FIRST on CMAKE_MODULE_PATH.

# --- Normalise the include hint to one canonical variable ---
if (PNG_INCLUDE_DIR AND EXISTS "${PNG_INCLUDE_DIR}/png.h")
  set(PNG_INCLUDE_DIRS "${PNG_INCLUDE_DIR}")
  set(PNG_PNG_INCLUDE_DIR "${PNG_INCLUDE_DIR}")
elseif (PNG_PNG_INCLUDE_DIR AND EXISTS "${PNG_PNG_INCLUDE_DIR}/png.h")
  set(PNG_INCLUDE_DIRS "${PNG_PNG_INCLUDE_DIR}")
endif()

# --- Create the imported target GDAL links against ---
if (PNG_LIBRARY AND EXISTS "${PNG_LIBRARY}")
  if (NOT TARGET PNG::PNG)
    add_library(PNG::PNG UNKNOWN IMPORTED GLOBAL)
    set_target_properties(PNG::PNG PROPERTIES
      IMPORTED_LINK_INTERFACE_LANGUAGES "C"
      IMPORTED_LOCATION "${PNG_LIBRARY}"
      INTERFACE_INCLUDE_DIRECTORIES "${PNG_INCLUDE_DIRS}")
    if (PNG_LIBRARY_RELEASE AND EXISTS "${PNG_LIBRARY_RELEASE}")
      set_property(TARGET PNG::PNG PROPERTY
        IMPORTED_CONFIGURATIONS RELEASE)
      set_target_properties(PNG::PNG PROPERTIES
        IMPORTED_LOCATION_RELEASE "${PNG_LIBRARY_RELEASE}")
    endif()
  endif()
  set(PNG_LIBRARIES "${PNG_LIBRARY}")
endif()

# --- Extract the version string
# (plain filesystem read) ---
# PNG_LIBPNG_VER_STRING appears mid-file (e.g. png.h:277), so we read the
# whole file and match the define substring (anchored to the define name,
# NOT to the line start -- the define is preceded by comment lines). The
# pattern uses character classes only (no quantifiers or nested groups):
# CMake's regex engine rejects `(.*?)\".*`-style patterns.
if (PNG_INCLUDE_DIRS)
  file(READ "${PNG_INCLUDE_DIRS}/png.h" _png_raw)
  string(REGEX MATCH "PNG_LIBPNG_VER_STRING[ \t]+\"([^\"]+)\"" _png_def "${_png_raw}")
  if (_png_def)
    string(REGEX REPLACE "^PNG_LIBPNG_VER_STRING[ \t]+\"" "" PNG_VERSION_STRING
      "${_png_def}")
    string(REGEX REPLACE "\"$" "" PNG_VERSION_STRING "${PNG_VERSION_STRING}")
  else()
    message(WARNING "PNG: could not extract PNG_VERSION_STRING from ${PNG_INCLUDE_DIRS}/png.h")
  endif()
  # GDAL calls find_package(PNG 1.6 REQUIRED). CMake's version gate sets
  # <Pkg>_FOUND to FALSE if <Pkg>_VERSION is unset, so mirror the
  # VERSION_STRING onto PNG_VERSION when the read above succeeded.
  if (PNG_VERSION_STRING)
    set(PNG_VERSION "${PNG_VERSION_STRING}")
  endif()
else()
  message(WARNING "PNG: no include dir available to read version string from")
endif()

# --- Report FOUND, bypassing any further search ---
if (PNG_LIBRARY AND EXISTS "${PNG_LIBRARY}"
    AND PNG_INCLUDE_DIRS AND EXISTS "${PNG_INCLUDE_DIRS}/png.h")
  set(PNG_FOUND TRUE)
else()
  set(PNG_FOUND FALSE)
endif()

mark_as_advanced(PNG_PNG_INCLUDE_DIR)
