# SPDX-FileCopyrightText: 2026 dan2
# SPDX-License-Identifier: GPL-2.0-or-later
cmake_minimum_required(VERSION 3.20)
project(ds4-plasmoid VERSION 0.1.1 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)
set(CMAKE_AUTORCC ON)

find_package(Qt6 6.6 REQUIRED COMPONENTS Core Gui Qml)
find_package(ECM 6.0 REQUIRED NO_MODULE)
set(CMAKE_MODULE_PATH ${ECM_MODULE_PATH} ${CMAKE_MODULE_PATH})
find_package(KF6 6.0 REQUIRED COMPONENTS CoreAddons Config I18n Notifications)

# QML plugin loaded from the applet package itself (contents/plugin).
add_library(ds4controlplugin SHARED
    src/ds4manager.cpp
    src/ds4manager.h
    src/ds4plugin.cpp
    src/resources.qrc
)
target_link_libraries(ds4controlplugin PRIVATE
    Qt6::Core Qt6::Gui Qt6::Qml
    KF6::CoreAddons KF6::ConfigCore KF6::I18n KF6::Notifications
)
set_target_properties(ds4controlplugin PROPERTIES
    LIBRARY_OUTPUT_DIRECTORY "${CMAKE_BINARY_DIR}/qml/org/dan2/ds4control"
)
configure_file(qml/qmldir "${CMAKE_BINARY_DIR}/qml/org/dan2/ds4control/qmldir" COPYONLY)

# Standalone CLI used to test the manager without Plasma.
add_executable(ds4ctl
    tools/ds4ctl.cpp
    src/ds4manager.cpp
    src/ds4manager.h
    src/resources.qrc
)
target_link_libraries(ds4ctl PRIVATE
    Qt6::Core Qt6::Gui
    KF6::CoreAddons KF6::ConfigCore KF6::I18n KF6::Notifications
)
set_target_properties(ds4ctl PROPERTIES
    RUNTIME_OUTPUT_DIRECTORY "${CMAKE_BINARY_DIR}"
)

# Assemble the complete, self-contained widget package. The plugin lives inside
# the package so Get New Widgets / kpackagetool can install it without root.
add_custom_target(stage_package ALL
    COMMAND "${CMAKE_COMMAND}" -E remove_directory "${CMAKE_BINARY_DIR}/package"
    COMMAND "${CMAKE_COMMAND}" -E copy_directory "${CMAKE_SOURCE_DIR}/package" "${CMAKE_BINARY_DIR}/package"
    COMMAND "${CMAKE_COMMAND}" -E make_directory "${CMAKE_BINARY_DIR}/package/contents/plugin"
    COMMAND "${CMAKE_COMMAND}" -E copy "$<TARGET_FILE:ds4controlplugin>" "${CMAKE_BINARY_DIR}/package/contents/plugin/libds4controlplugin.so"
    COMMAND "${CMAKE_COMMAND}" -E copy "${CMAKE_SOURCE_DIR}/qml/qmldir" "${CMAKE_BINARY_DIR}/package/contents/plugin/qmldir"
    DEPENDS ds4controlplugin
    COMMENT "Staging self-contained applet package in build/package"
    VERBATIM
)

# Zip archive for manual distribution / KDE Store submission.
add_custom_target(plasmoid_archive ALL
    COMMAND "${CMAKE_COMMAND}" -E tar cf "${CMAKE_BINARY_DIR}/org.dan2.ds4control-${PROJECT_VERSION}.plasmoid" --format=zip -- .
    WORKING_DIRECTORY "${CMAKE_BINARY_DIR}/package"
    DEPENDS stage_package
    COMMENT "Packing org.dan2.ds4control-${PROJECT_VERSION}.plasmoid"
    VERBATIM
)
