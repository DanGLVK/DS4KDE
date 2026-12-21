# SPDX-FileCopyrightText: 2026 dan2
# SPDX-License-Identifier: GPL-2.0-or-later
cmake_minimum_required(VERSION 3.20)
project(ds4-plasmoid VERSION 0.1.0 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)
set(CMAKE_AUTORCC ON)

find_package(Qt6 6.6 REQUIRED COMPONENTS Core Gui Qml)
find_package(ECM 6.0 REQUIRED NO_MODULE)
set(CMAKE_MODULE_PATH ${ECM_MODULE_PATH} ${CMAKE_MODULE_PATH})
find_package(KF6 6.0 REQUIRED COMPONENTS CoreAddons Config I18n Notifications)

# QML plugin loaded by Plasma's applet process.
add_library(ds4controlplugin SHARED
    src/ds4manager.cpp
    src/ds4manager.h
    src/ds4plugin.cpp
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
)
target_link_libraries(ds4ctl PRIVATE
    Qt6::Core Qt6::Gui
    KF6::CoreAddons KF6::ConfigCore KF6::I18n KF6::Notifications
)
set_target_properties(ds4ctl PROPERTIES
    RUNTIME_OUTPUT_DIRECTORY "${CMAKE_BINARY_DIR}"
)
