# FindJPEG.cmake -- wasm override for the geodot web build.
#
# Same situation as FindPNG: the built-in module's find_path/find_library
# are filtered to the Emscripten sysroot once emcmake's toolchain sets
# CMAKE_FIND_ROOT_PATH_MODE_* = ONLY, so our static prefix is invisible to
# the standard search. GDAL passes the absolute hints (-DJPEG_INCLUDE_DIR,
# -DJPEG_LIBRARY); this module honours them with EXISTS/file() (pure
# filesystem calls, unfiltered) and exposes JPEG::JPEG + JPEG_FOUND.
#
# Place this directory FIRST on CMAKE_MODULE_PATH.

# --- Normalise the include hint to one canonical variable ---
if (JPEG_INCLUDE_DIRS AND EXISTS "${JPEG_INCLUDE_DIRS}/jpeglib.h")
  set(JPEG_INCLUDE_DIR "${JPEG_INCLUDE_DIRS}")
elseif (JPEG_INCLUDE_DIR AND EXISTS "${JPEG_INCLUDE_DIR}/jpeglib.h")
  # already normal
else()
  message(WARNING "JPEG: no JPEG include dir with jpeglib.h found")
  set(JPEG_INCLUDE_DIR "")
  set(JPEG_INCLUDE_DIRS "")
endif()

# --- Create the imported target GDAL links against ---
if (JPEG_LIBRARY AND EXISTS "${JPEG_LIBRARY}")
  if (NOT TARGET JPEG::JPEG)
    add_library(JPEG::JPEG UNKNOWN IMPORTED GLOBAL)
    set_target_properties(JPEG::JPEG PROPERTIES
      IMPORTED_LINK_INTERFACE_LANGUAGES "C"
      IMPORTED_LOCATION "${JPEG_LIBRARY}"
      INTERFACE_INCLUDE_DIRECTORIES "${JPEG_INCLUDE_DIRS}")
    if (JPEG_LIBRARY_RELEASE AND EXISTS "${JPEG_LIBRARY_RELEASE}")
      set_property(TARGET JPEG::JPEG PROPERTY
        IMPORTED_CONFIGURATIONS RELEASE)
      set_target_properties(JPEG::JPEG PROPERTIES
        IMPORTED_LOCATION_RELEASE "${JPEG_LIBRARY_RELEASE}")
    endif()
  endif()
  set(JPEG_LIBRARIES "${JPEG_LIBRARY}")
endif()

# --- Extract the version string (plain filesystem read) ---
# JPEG_LIB_VERSION / JPEG_VLIB_VERSION may differ by source (libjpeg-turbo
# vs IJG). We don't strictly need it for the wasm build, but set JPEG_VERSION
# to something sensible if we can read it.
if (JPEG_INCLUDE_DIRS)
  if (EXISTS "${JPEG_INCLUDE_DIRS}/libjpeg-turbo/VERSION"
      OR EXISTS "${JPEG_INCLUDE_DIRS}/version.h")
    message(VERBOSE "JPEG: attempting to read version from header")
  endif()
endif()

# --- Report FOUND, bypassing any further search ---
if (JPEG_LIBRARY AND EXISTS "${JPEG_LIBRARY}"
    AND JPEG_INCLUDE_DIR AND EXISTS "${JPEG_INCLUDE_DIR}/jpeglib.h")
  set(JPEG_FOUND TRUE)
else()
  set(JPEG_FOUND FALSE)
endif()

mark_as_advanced(JPEG_INCLUDE_DIR)
