#    Copyright (C) 2023 Modelon AB
#
#    This program is free software: you can redistribute it and/or modify
#    it under the terms of the BSD style license.
#
#    This program is distributed in the hope that it will be useful,
#    but WITHOUT ANY WARRANTY; without even the implied warranty of
#    MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
#    FMILIB_License.txt file for more details.
#
#    You should have received a copy of the FMILIB_License.txt file
#    along with this program. If not, contact Modelon AB <http://www.modelon.com>.

if(FMILIB_SYSTEM_ZLIB)

    include(FindZLIB)

    find_package(ZLIB)
    if(NOT ZLIB_FOUND)
        message(FATAL_ERROR "Could not locate ZLIB using find_package.")
    endif()

    add_library(zlib STATIC IMPORTED ZLIB::ZLIB)
    ## ZLIB_INCLUDE_DIRS set by FindZLIB
    set_target_properties(
        zlib PROPERTIES
        IMPORTED_LOCATION "${ZLIB_LIBRARIES}"
        INCLUDE_DIRECTORIES "${ZLIB_INCLUDE_DIRS}"
    )

else() # build zlib from ThirdParty/zlib

    set(ZLIB_PREFIX "${FMILIB_THIRDPARTYLIBS}/Zlib/zlib-1.4")
    set(ZLIB_SOURCE_DIR "${FMILIB_THIRDPARTYLIBS}/Zlib/zlib-1.4")
    set(ZLIB_INSTALL_DIR "${CMAKE_BINARY_DIR}/zlibext/install")

    include(ExternalProject)
    ExternalProject_Add(
        zlibext
        PREFIX      "${ZLIB_PREFIX}"
        SOURCE_DIR  "${ZLIB_SOURCE_DIR}"
        BINARY_DIR  "${CMAKE_BINARY_DIR}/zlibext"
        INSTALL_DIR "${ZLIB_INSTALL_DIR}"
        TMP_DIR     "${CMAKE_BINARY_DIR}/zlibext/temp"
        STAMP_DIR   "${CMAKE_BINARY_DIR}/zlibext/stamp"
    )

    # zlib >= 1.3.2 CMake: build only the static library, no tests/examples.
    # The install step is still needed to get zlib.h and the generated zconf.h
    # into ${ZLIB_INSTALL_DIR}/include.
    set(ZLIB_SETTINGS
        -DZLIB_BUILD_SHARED:BOOL=OFF
        -DZLIB_BUILD_STATIC:BOOL=ON
        -DZLIB_BUILD_TESTING:BOOL=OFF
        -DZLIB_INSTALL:BOOL=ON
        -DCMAKE_POSITION_INDEPENDENT_CODE:BOOL=ON
        -DCMAKE_INSTALL_PREFIX:PATH=${CMAKE_BINARY_DIR}/zlibext/install
        -DCMAKE_INSTALL_LIBDIR:PATH=lib
        -DCMAKE_INSTALL_INCLUDEDIR:PATH=include
        -DCMAKE_BUILD_TYPE=${CMAKE_BUILD_TYPE}
    )

    ExternalProject_Add_Step(
        zlibext dependent_reconfigure
        DEPENDEES configure
        DEPENDERS build
        COMMAND ${CMAKE_COMMAND} -E echo "Running:  ${CMAKE_COMMAND} -G \"${CMAKE_GENERATOR}\"  ${ZLIB_SETTINGS} ${ZLIB_SOURCE_DIR}"
        COMMAND ${CMAKE_COMMAND} -G "${CMAKE_GENERATOR}" ${ZLIB_SETTINGS} "${ZLIB_SOURCE_DIR}"
        DEPENDS ${CMAKE_BINARY_DIR}/CMakeCache.txt
        WORKING_DIRECTORY ${CMAKE_BINARY_DIR}/zlibext
    )

    # zlib static library naming (zlib >= 1.3.2 CMake):
    #   Unix/Cygwin: libz.a, MinGW: libzs.a, MSVC: libzs.lib
    #   On WIN32 zlib forces CMAKE_DEBUG_POSTFIX "d" (e.g. libzsd.a, libzsd.lib).
    if(WIN32 AND NOT CYGWIN)
        set(ZLIB_LIB_SUFFIX s)
        set(ZLIB_WIN32_DEBUG_POSTFIX d)
    endif()
    if(MSVC)
        set(ZLIB_LIB_PREFIX lib)
    else()
        set(ZLIB_LIB_PREFIX ${CMAKE_STATIC_LIBRARY_PREFIX})
    endif()

    if("${CMAKE_CFG_INTDIR}" STREQUAL ".")
        set(ZLIB_LIBDIR "${CMAKE_BINARY_DIR}/zlibext")
        if("${CMAKE_BUILD_TYPE}" STREQUAL "Debug")
            set(ZLIB_DEBUG_POSTFIX "${ZLIB_WIN32_DEBUG_POSTFIX}")
        else()
            set(ZLIB_DEBUG_POSTFIX "")
        endif()
        set(zlib_lib       "${ZLIB_LIBDIR}/${ZLIB_LIB_PREFIX}z${ZLIB_LIB_SUFFIX}${ZLIB_DEBUG_POSTFIX}${CMAKE_STATIC_LIBRARY_SUFFIX}")
        set(zlib_lib_debug "${zlib_lib}")
    else()
        set(ZLIB_LIBDIR "${CMAKE_BINARY_DIR}/zlibext/${CMAKE_CFG_INTDIR}")
        set(zlib_lib       "${ZLIB_LIBDIR}/${ZLIB_LIB_PREFIX}z${ZLIB_LIB_SUFFIX}${CMAKE_STATIC_LIBRARY_SUFFIX}")
        set(zlib_lib_debug "${ZLIB_LIBDIR}/${ZLIB_LIB_PREFIX}z${ZLIB_LIB_SUFFIX}${ZLIB_WIN32_DEBUG_POSTFIX}${CMAKE_STATIC_LIBRARY_SUFFIX}")
    endif()

    add_custom_command(
        # OUTPUT: Workaround to make it explicit that target 'zlib' produces 'zlib_lib'. (Ninja complains otherwise.)
        OUTPUT "${zlib_lib}"
        DEPENDS zlibext
    )
    add_custom_target(tmp_zlib DEPENDS ${zlib_lib})

    add_library(zlib STATIC IMPORTED)
    set(ZLIB_INCLUDE_DIRS "${CMAKE_BINARY_DIR}/zlibext/install/include")
    set_target_properties(
        zlib PROPERTIES
        IMPORTED_LOCATION "${zlib_lib}"
        IMPORTED_LOCATION_DEBUG "${zlib_lib_debug}"
        INCLUDE_DIRECTORIES "${ZLIB_INCLUDE_DIRS}"
    )

    add_dependencies(zlib tmp_zlib)

    if(FMILIB_INSTALL_SUBLIBS)
        install(FILES "${zlib_lib}" DESTINATION lib)
    endif()

endif()
