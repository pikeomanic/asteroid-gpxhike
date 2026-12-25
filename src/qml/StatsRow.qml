/*
 * Copyright (C) 2026 Heino Schneider <Pikeomanic@users.noreply.github.com>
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

// One row of the statistics page: a grey caption on the left and the white
// bold value on the right (see StatsPage.qml). Its own file rather than an
// inline component: with qmlcachegen (--bare) an inline component in
// StatsPage.qml broke the type lookup of the imported Nemo.Mce types.
//
// Since 1.8.0 the sizes are settable (the summary page uses slightly
// smaller rows to fit eight values), and a row can carry TWO caption/value
// pairs side by side (caption2/valueText2): the summary page shows
// "+ Hm ↑ | + Hm ↓" and "Ø Puls | Max Puls" that way.
Item {
    id: row

    property string caption: ""
    property string valueText: "--"
    // Second pair (left/right halves of the row); empty caption2 = one pair
    property string caption2: ""
    property string valueText2: "--"

    property real rowWidth: Dims.w(80)
    property real rowHeight: Dims.l(9.5)
    property real captionFont: Dims.l(6)
    property real valueFont: Dims.l(7.5)
    // The two halves of a pair row are narrower: smaller fonts
    property real pairCaptionFont: Dims.l(5)
    property real pairValueFont: Dims.l(6.5)
    // Gap between the two halves
    property real pairGap: Dims.l(2.5)

    readonly property color colorGrey: "#9a9a9a"

    width: row.rowWidth
    height: row.rowHeight

    // The single pair
    Item {
        visible: row.caption2 === ""
        anchors.fill: parent
        Label {
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            font.pixelSize: row.captionFont
            color: row.colorGrey
            style: Text.Outline
            styleColor: "#000000"
            text: row.caption
        }
        Label {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            font.pixelSize: row.valueFont
            font.bold: true
            color: "#ffffff"
            style: Text.Outline
            styleColor: "#000000"
            text: row.valueText
        }
    }

    // Two pairs: [caption value]   [caption2 valueText2]
    Item {
        visible: row.caption2 !== ""
        anchors.fill: parent

        Item {
            id: leftHalf
            width: (parent.width - row.pairGap) / 2
            height: parent.height
            Label {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                font.pixelSize: row.pairCaptionFont
                color: row.colorGrey
                style: Text.Outline
                styleColor: "#000000"
                text: row.caption
            }
            Label {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                font.pixelSize: row.pairValueFont
                font.bold: true
                color: "#ffffff"
                style: Text.Outline
                styleColor: "#000000"
                text: row.valueText
            }
        }
        Item {
            x: leftHalf.width + row.pairGap
            width: leftHalf.width
            height: parent.height
            Label {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                font.pixelSize: row.pairCaptionFont
                color: row.colorGrey
                style: Text.Outline
                styleColor: "#000000"
                text: row.caption2
            }
            Label {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                font.pixelSize: row.pairValueFont
                font.bold: true
                color: "#ffffff"
                style: Text.Outline
                styleColor: "#000000"
                text: row.valueText2
            }
        }
    }
}
