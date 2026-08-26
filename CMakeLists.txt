cmake_minimum_required(VERSION 3.20)

project(odin_draco LANGUAGES CXX)

option(DRACO_C_SHARED "Build the Draco C API as a shared library" OFF)

set(CMAKE_POSITION_INDEPENDENT_CODE ON)

set(DRACO_ANIMATION_ENCODING OFF CACHE BOOL "" FORCE)
set(DRACO_BUILD_EXECUTABLES OFF CACHE BOOL "" FORCE)
set(DRACO_INSTALL OFF CACHE BOOL "" FORCE)
set(DRACO_MAYA_PLUGIN OFF CACHE BOOL "" FORCE)
set(DRACO_TESTS OFF CACHE BOOL "" FORCE)
set(DRACO_TRANSCODER_SUPPORTED OFF CACHE BOOL "" FORCE)
set(DRACO_UNITY_PLUGIN OFF CACHE BOOL "" FORCE)

add_subdirectory(draco EXCLUDE_FROM_ALL)

if(MSVC)
    set(DRACO_CORE_TARGET draco)
else()
    set(DRACO_CORE_TARGET draco_static)
endif()

if(DRACO_C_SHARED)
    add_library(draco_c SHARED draco/src/draco/unity/draco_unity_plugin.cc)
else()
    add_library(draco_c STATIC draco/src/draco/unity/draco_unity_plugin.cc)
endif()

target_compile_definitions(draco_c PRIVATE DRACO_UNITY_PLUGIN)
target_include_directories(
    draco_c
    PRIVATE
        "${CMAKE_CURRENT_BINARY_DIR}"
        "${CMAKE_CURRENT_SOURCE_DIR}/draco/src"
)
target_link_libraries(draco_c PRIVATE ${DRACO_CORE_TARGET})
