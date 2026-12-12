set(
    SRC
    main.cpp
    gpxfilelist.cpp
    singleinstance.cpp
)
set(
    HEADERS
    gpxfilelist.h
    singleinstance.h
    instancepaths.h
)

add_library(${CMAKE_PROJECT_NAME} ${SRC} ${HEADERS})

# The app talks to MCE (QDBusConnection) and to the keep-alive helper
# (QLocalSocket), see gpxfilelist.cpp.
find_package(Qt6 REQUIRED COMPONENTS Core DBus Network)
target_link_libraries(${CMAKE_PROJECT_NAME} PRIVATE Qt6::DBus Qt6::Network)

asteroid_app_qml_module(${CMAKE_PROJECT_NAME}
	qml/main.qml
	qml/SelectPage.qml
	qml/NavPage.qml
	qml/StatsPage.qml
	qml/StatsRow.qml
	qml/MountainIcon.qml
	qml/TrackCanvas.qml
	qml/gpx.js
	qml/offtrack.js
	qml/stats.js
	qml/fixevidence.js
)

set_target_properties(${CMAKE_PROJECT_NAME} PROPERTIES PREFIX "")

target_link_libraries(
	${CMAKE_PROJECT_NAME}
	PUBLIC
		Asteroid::AsteroidApp6
)

install(
	TARGETS ${CMAKE_PROJECT_NAME}
	DESTINATION ${CMAKE_INSTALL_LIBDIR}
)

# --- keep-alive helper (started on demand) -------------------------------
# The app starts this user service when navigation begins and keeps a
# connection to its socket open; the helper exits by itself when the app
# ends (see keeper.cpp). NOT enabled at boot on purpose: a boot-time daemon
# relaunched the app on every wake from a stale resume flag (<= 1.4.1).
add_executable(gpxhike-keeper keeper.cpp)
set_target_properties(gpxhike-keeper PROPERTIES PREFIX "")
target_link_libraries(gpxhike-keeper PRIVATE Qt6::Core Qt6::DBus Qt6::Network)

install(
	TARGETS gpxhike-keeper
	DESTINATION ${CMAKE_INSTALL_LIBEXECDIR}
)

install(
	FILES asteroid-gpxhike-keeper.service
	DESTINATION ${CMAKE_INSTALL_PREFIX}/lib/systemd/user
)