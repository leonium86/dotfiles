cmake_minimum_required(VERSION 3.21)
project(thinkpad_t480_fancontrol_qml VERSION 1.0.0 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)

find_package(Qt6 6.5 REQUIRED COMPONENTS Core DBus Qml)

if(COMMAND qt_policy)
    qt_policy(SET QTP0001 NEW)
endif()

qt6_add_qml_module(thinkpadfanqml
    URI org.thinkpad.fancontrol
    VERSION 1.0
    PLUGIN_TARGET thinkpadfanqml
    OUTPUT_DIRECTORY "${CMAKE_BINARY_DIR}/qml/org/thinkpad/fancontrol"
    SOURCES
        FanControlClient.h
        FanControlClient.cpp
)

target_link_libraries(thinkpadfanqml PRIVATE
    Qt6::Core
    Qt6::DBus
    Qt6::Qml
)

install(DIRECTORY "${CMAKE_BINARY_DIR}/qml/org/thinkpad/fancontrol/"
    DESTINATION "org/thinkpad/fancontrol"
)
