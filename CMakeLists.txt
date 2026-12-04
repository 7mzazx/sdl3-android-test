cmake_minimum_required(VERSION 3.22)
#set_property(GLOBAL PROPERTY RULE_LAUNCH_COMPILE "${CMAKE_COMMAND} -E time")
#set_property(GLOBAL PROPERTY RULE_LAUNCH_LINK    "${CMAKE_COMMAND} -E time")
#set_property(GLOBAL PROPERTY RULE_LAUNCH_CUSTOM  "${CMAKE_COMMAND} -E time")

#-------------------CheckCacheForcePATH---------------------------#
function(SCCFP_set var path)
    set(${var} "${path}" CACHE PATH "" FORCE)
    if(NOT IS_DIRECTORY "${path}")
        message(SEND_ERROR "${var} does not exist: ${path}")
    endif()
endfunction()

#-----------------------------------------------------------------#



#------------------commonPaths------------------------------------#
SCCFP_set(PROJECT_ROOT        "${CMAKE_SOURCE_DIR}"                         )
SCCFP_set(DEPENDENCIES        "${PROJECT_ROOT}/dependencies"                )
SCCFP_set(ANDROID_NDK_PATH    "${DEPENDENCIES}/android_NDK/android-ndk-r30" )
SCCFP_set(ANDROID_SDK_PATH    "${DEPENDENCIES}/android-sdk"                 )
SCCFP_set(CLAY_DIR            "${DEPENDENCIES}/clay"                        )
SCCFP_set(SDL_DIR             "${DEPENDENCIES}/SDL3-3.4.22"                        )

#-----------------------------------------------------------------#



#------------------toolchain options------------------------------#
set(ANDROID_ABI      "arm64-v8a"          CACHE STRING "Target ABI"       )
set(MIN_SDK          "24"                 CACHE STRING "Minimum API level")
set(ANDROID_PLATFORM "android-${MIN_SDK}" CACHE STRING "Don't edit this"  )
if(NOT CMAKE_TOOLCHAIN_FILE)
    set(CMAKE_TOOLCHAIN_FILE "${ANDROID_NDK_PATH}/build/cmake/android.toolchain.cmake")
endif()

#-----------------------------------------------------------------#



#------------------project----------------------------------------#
#set(CMAKE_BUILD_TYPE Release CACHE STRING "Build type")
project(clay_sdl3_android C)
set(CMAKE_C_STANDARD 11)
set(CMAKE_C_STANDARD_REQUIRED ON)
set(CMAKE_POSITION_INDEPENDENT_CODE ON)
set(CMAKE_EXPORT_COMPILE_COMMANDS ON)   # for clangd

#-----------------------------------------------------------------#



#------------------making libSDL3.so------------------------------#
set(SDL_SHARED ON  CACHE BOOL "" FORCE)
set(SDL_STATIC OFF CACHE BOOL "" FORCE)
set(SDL_TEST   OFF CACHE BOOL "" FORCE)
set(SDL_TESTS  OFF CACHE BOOL "" FORCE)
add_subdirectory("${SDL_DIR}" "${PROJECT_ROOT}/build/sdl")
add_subdirectory(/home/coder/projects/sdl3_clay_android_test/dependencies/SDL_ttf "${PROJECT_ROOT}/build/SDL_ttf" )
add_subdirectory(/home/coder/projects/sdl3_clay_android_test/dependencies/SDL_image "${PROJECT_ROOT}/build/SDL_image" )

#-----------------------------------------------------------------#



#------------------making libmain.so------------------------------#
add_library(main SHARED
    ${PROJECT_ROOT}/app/source/main/native/main.c
)

target_include_directories(main PRIVATE
    ${CLAY_DIR}                  # for clay.h
)

target_link_libraries(main PRIVATE
    SDL3::SDL3
    SDL3_ttf::SDL3_ttf
	SDL3_image::SDL3_image
    android
    log
)

#-----------------------------------------------------------------#

#------------------packagingAPK-----------------------------------#
add_custom_target(packageAPK ALL
    COMMAND ${CMAKE_COMMAND} -E env
            PROJECT_ROOT=${PROJECT_ROOT}
            ANDROID_ABI=${ANDROID_ABI}
            MIN_SDK=${MIN_SDK}
            TARGET_SDK=33
            BT=${ANDROID_SDK_PATH}/build-tools/37.0.0
            PLAT=${ANDROID_SDK_PATH}/platforms/android-37.0
            KEYSTORE=/home/coder/projects/android/debug.keystore
            SDL_JAVA=${SDL_DIR}/android-project/app/src/main/java/org/libsdl/app
            SDL_RES=${SDL_DIR}/android-project/app/src/main/res
            bash -c "bash '${PROJECT_ROOT}/packageApk.sh'"
    DEPENDS main SDL3-shared
    VERBATIM
)
#-----------------------------------------------------------------#