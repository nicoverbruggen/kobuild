cmake_minimum_required(VERSION 3.22)
project(KoboTestRuntime LANGUAGES CXX)

find_package(Qt${major} REQUIRED COMPONENTS Core Sql)
get_target_property(driver Qt${major}::QSQLiteDriverPlugin LOCATION)
get_filename_component(plugins "${driver}/../.." ABSOLUTE)
foreach(file "${driver}" "${plugins}/platforms/libqoffscreen.so")
    if(NOT EXISTS "${file}")
        message(FATAL_ERROR "Missing Kobo test plugin: ${file}")
    endif()
endforeach()

# Make sure host compression preferences do not change the required Qt ABI.
if(major EQUAL 6)
    get_target_property(rcc Qt6::rcc LOCATION)
    string(REPEAT "resource probe" 500 payload)
    file(WRITE "${CMAKE_CURRENT_BINARY_DIR}/probe.txt" "${payload}")
    file(WRITE "${CMAKE_CURRENT_BINARY_DIR}/probe.qrc" "<RCC><qresource><file>probe.txt</file></qresource></RCC>")
    execute_process(COMMAND "${rcc}" probe.qrc WORKING_DIRECTORY "${CMAKE_CURRENT_BINARY_DIR}"
        OUTPUT_VARIABLE source COMMAND_ERROR_IS_FATAL ANY)
    if(NOT source MATCHES "qt_resourceFeatureZlib" OR source MATCHES "qt_resourceFeatureZstd")
        message(FATAL_ERROR "Expected zlib resource compression")
    endif()
endif()
