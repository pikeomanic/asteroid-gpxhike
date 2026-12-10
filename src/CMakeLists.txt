set(
    SRC
    main.cpp
    gpxfilelist.cpp
)
set(
    HEADERS
    gpxfilelist.h
)

add_library(${CMAKE_PROJECT_NAME} ${SRC} ${HEADERS})

asteroid_app_qml_module(${CMAKE_PROJECT_NAME}
	qml/main.qml
	qml/SelectPage.qml
	qml/NavPage.qml
	qml/StatsPage.qml
	qml/StatsRow.qml
	qml/TrackCanvas.qml
	qml/gpx.js
	qml/offtrack.js
	qml/stats.js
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

# --- keep-in-foreground helper daemon -----------------------------------
# Listens for MCE display-on signals and relaunches the app while the
# navigation resume flag is set (see keeper.cpp).
find_package(Qt6 REQUIRED COMPONENTS Core DBus)

add_executable(gpxhike-keeper keeper.cpp)
set_target_properties(gpxhike-keeper PROPERTIES PREFIX "")
target_link_libraries(gpxhike-keeper PRIVATE Qt6::Core Qt6::DBus)

install(
	TARGETS gpxhike-keeper
	DESTINATION ${CMAKE_INSTALL_LIBEXECDIR}
)

install(
	FILES asteroid-gpxhike-keeper.service
	DESTINATION ${CMAKE_INSTALL_PREFIX}/lib/systemd/user
)

# Auto-enable the user service (equivalent of "systemctl --user enable")
install(CODE "
	set(_userdir \"\$ENV{DESTDIR}\${CMAKE_INSTALL_PREFIX}/lib/systemd/user\")
	file(MAKE_DIRECTORY \"\${_userdir}/default.target.wants\")
	file(CREATE_LINK
		\"../asteroid-gpxhike-keeper.service\"
		\"\${_userdir}/default.target.wants/asteroid-gpxhike-keeper.service\"
		SYMBOLIC)
")