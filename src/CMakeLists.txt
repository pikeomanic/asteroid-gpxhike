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
	qml/TrackCanvas.qml
	qml/gpx.js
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