set(
    SRC
    main.cpp
    gpxfilelist.cpp
    fitbasebridge.cpp
    singleinstance.cpp
)
set(
    HEADERS
    gpxfilelist.h
    fitbasebridge.h
    singleinstance.h
    instancepaths.h
)

add_library(${CMAKE_PROJECT_NAME} ${SRC} ${HEADERS})

# The single instance guard talks over a QLocalSocket/QLocalServer
# (see singleinstance.cpp); the fitbase bridge reads fitbase's QSettings
# and JSON (QtCore only).
find_package(Qt6 REQUIRED COMPONENTS Core Network Sensors)
target_link_libraries(${CMAKE_PROJECT_NAME} PRIVATE Qt6::Network Qt6::Sensors)

asteroid_app_qml_module(${CMAKE_PROJECT_NAME}
	qml/main.qml
	qml/SelectPage.qml
	qml/TrackDetailPage.qml
	qml/NavPage.qml
	qml/RecordPage.qml
	qml/StatsPage.qml
	qml/StatsRow.qml
	qml/SettingsPage.qml
	qml/SummaryPage.qml
	qml/QuestionOverlay.qml
	qml/TextButton.qml
	qml/StopButton.qml
	qml/MountainIcon.qml
	qml/TurnIcon.qml
	qml/TrackCanvas.qml
	qml/gpx.js
	qml/offtrack.js
	qml/stats.js
	qml/fixevidence.js
	qml/heading.js
	qml/hike.js
	qml/record.js
	qml/prefs.js
	qml/hr.js
	qml/units.js
	qml/turnalert.js
	qml/fixstamp.js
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


# Keep-alive note: up to 1.4.11 a helper binary (gpxhike-keeper) plus a
# systemd user unit were built here. They are gone -- the app stays
# resident across display-off through the lipstick compositor patch alone
# (see main.qml: syncOverrides, and yocto/appends/asteroid-launcher).
