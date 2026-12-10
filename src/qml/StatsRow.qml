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

// One row of the statistics page: a grey caption on the left and the white
// bold value on the right (see StatsPage.qml). Its own file rather than an
// inline component: with qmlcachegen (--bare) an inline component in
// StatsPage.qml broke the type lookup of the imported Nemo.Mce types.
Item {
    id: row

    property string caption: ""
    property string valueText: "--"

    readonly property color colorGrey: "#9a9a9a"

    width: Dims.w(80)
    height: Dims.l(9.5)

    Label {
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        font.pixelSize: Dims.l(6)
        color: row.colorGrey
        style: Text.Outline
        styleColor: "#000000"
        text: row.caption
    }
    Label {
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        font.pixelSize: Dims.l(7.5)
        font.bold: true
        color: "#ffffff"
        style: Text.Outline
        styleColor: "#000000"
        text: row.valueText
    }
}
