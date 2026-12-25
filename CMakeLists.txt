cmake_minimum_required(VERSION 3.20)

project(
	asteroid-gpxhike
	VERSION 1.4.11
	DESCRIPTION "GPX track navigation app for AsteroidOS"
)

find_package(ECM REQUIRED NO_MODULE)
find_package(AsteroidApp6 REQUIRED)

set(CMAKE_MODULE_PATH ${ECM_MODULE_PATH} ${ASTEROID_MODULE_PATH})

include(FeatureSummary)
include(GNUInstallDirs)
include(ECMFindQmlModule)
include(Asteroid6CMakeSettings)
include(Asteroid6Translations)

ecm_find_qmlmodule(QtPositioning 6.10)
# Heart rate (1.7.0): the watch's PPG sensor as QtSensors' QHrmSensor,
# created in C++ (main.cpp: gpxHrSensor) and handed to QML as a context
# property -- NOT as a QML type (see main.cpp: destroying a started sensor
# crashes, a context property object is never destroyed by the engine).
# Library: find_package(Qt6 Sensors) in src/CMakeLists.txt, runtime
# package qtsensors.

add_subdirectory(src)

configure_file(
	${CMAKE_CURRENT_SOURCE_DIR}/asteroid-gpxhike.in
	${CMAKE_BINARY_DIR}/asteroid-gpxhike
	@ONLY
)

install(
	PROGRAMS ${CMAKE_BINARY_DIR}/asteroid-gpxhike
	DESTINATION ${CMAKE_INSTALL_BINDIR}
)

build_translations(i18n)
generate_desktop(${CMAKE_SOURCE_DIR} asteroid-gpxhike)

feature_summary(WHAT ALL FATAL_ON_MISSING_REQUIRED_PACKAGES)

set(CMAKE_INSTALL_SO_NO_EXE 0 CACHE INTERNAL "Install .so files with execute permission.")
set(CPACK_GENERATOR "DEB")
string(TOLOWER "${CMAKE_PROJECT_NAME}" lcproject_name)
set(CPACK_DEBIAN_FILE_NAME "${lcproject_name}-${CMAKE_PROJECT_VERSION}.ipk")
set(CPACK_STRIP_FILES TRUE)
if ($ENV{OECORE_TARGET_ARCH} MATCHES "i686")
    set(CPACK_DEBIAN_PACKAGE_ARCHITECTURE "qemux86")
else()
    set(CPACK_DEBIAN_PACKAGE_ARCHITECTURE "armv7vehf-neon")
endif()
if (NOT CPACK_PACKAGE_CONTACT)
    set(CPACK_PACKAGE_CONTACT bogus@example.org)
    message(WARNING "No package contact specified: using ${CPACK_PACKAGE_CONTACT}")
endif()
include(CPack)