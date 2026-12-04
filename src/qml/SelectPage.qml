/*
 * Copyright (C) 2026
 *
 * This program is free software: you can redistribute it and/or modify
 * it under the terms of the GNU General Public License as published by
 * the Free Software Foundation, either version 3 of the License, or
 * (at your option) any later version.
 *
 * This program is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the
 * GNU General Public License for more details.
 *
 * You should have received a copy of the GNU General Public License
 * along with this program. If not, see <http://www.gnu.org/licenses/>.
 */

import QtQuick
import org.asteroid.controls
import org.asteroid.utils

// First page: pick one of the GPX files stored on the watch.
Item {
    id: page

    property string loadErrorText: ""

    signal selectRequested(var file)
    signal dismissError()

    ListView {
        id: trackList
        anchors.fill: parent
        clip: true
        spacing: 0
        model: gpxFiles.files
        visible: gpxFiles.files.length > 0

        header: Item { width: trackList.width; height: Dims.l(16) }
        footer: Item { width: trackList.width; height: Dims.l(16) }

        delegate: ListItem {
            width: trackList.width
            title: modelData.name
            iconName: "ios-map-outline"
            labelFontSize: Dims.l(8)
            onClicked: page.selectRequested(modelData)
        }
    }

    // No files found: explain where to put them
    Column {
        anchors.centerIn: parent
        spacing: Dims.h(3)
        visible: gpxFiles.files.length === 0
        width: parent.width - Dims.w(20)

        Icon {
            name: "ios-map-outline"
            width: Dims.l(20)
            height: width
            anchors.horizontalCenter: parent.horizontalCenter
        }

        Label {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            wrapMode: Text.Wrap
            font.pixelSize: Dims.l(6)
            //% "No GPX files found in:"
            text: qsTrId("id-no-gpx-files") + "\n" + gpxFiles.searchPathsHint
        }
    }

    // Loading errors (invalid GPX etc.) as a dismissible toast
    Rectangle {
        id: errorToast
        anchors.centerIn: parent
        width: parent.width * 0.86
        height: Math.max(errorLabel.implicitHeight + Dims.h(8), Dims.h(20))
        radius: Dims.l(6)
        color: "#cc202020"
        opacity: loadErrorText !== "" ? 1 : 0
        visible: opacity > 0

        Behavior on opacity { NumberAnimation { duration: 200 } }

        Label {
            id: errorLabel
            anchors.centerIn: parent
            width: parent.width - Dims.w(10)
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            wrapMode: Text.Wrap
            font.pixelSize: Dims.l(5)
            color: "#ff7a70"
            text: loadErrorText
        }

        MouseArea {
            anchors.fill: parent
            onClicked: page.dismissError()
        }
    }
}