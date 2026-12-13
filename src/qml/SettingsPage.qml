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

import "prefs.js" as Prefs

// Settings (1.6.0): opened with the cog on the statistics page (one layer
// further right). Back arrow top left, title, then the rows in the usual
// AsteroidOS list style (OptionCycler, LabeledSwitch, IntSelector):
// length units; heart rate / calorie tracking (off by default) with the
// measurement rate, sex, age and weight -- those four stay disabled and
// dimmed until the tracking is switched on. "Save" at the bottom is
// disabled until something differs from the saved settings.
//
// The page edits a DRAFT (its own properties, so bindings notify) and
// reports every change to main.qml (edited). Saving is main.qml's job
// (saveRequested): the saved settings then change, `dirty` turns false and
// the button is disabled again. Leaving the page with unsaved changes is
// not intercepted here -- the LayerStack pops a page itself after the back
// swipe -- main.qml notices the page going away and asks "Save?" over the
// statistics page (ja/nein).
Item {
    id: page

    // Set by the LayerStack like for every layer
    property int depth
    property var pop

    // The saved settings (binding to main.qml's settings; reassigned on save)
    property var saved: Prefs.defaults()
    // Draft at the time the page was opened (main.qml copies the settings)
    property var initialDraft: null

    // The draft being edited
    property string unit: Prefs.UNIT_METRIC
    property bool hr: false
    property string hrMode: Prefs.HR_PER_MINUTE
    property string sex: Prefs.SEX_MALE
    property int age: 40
    property int weight: 75

    readonly property bool dirty: Prefs.differs(saved, current())

    signal saveRequested()
    signal edited(var draft)

    // False until the page has loaded its draft: the property initial
    // values already fire the change handlers while the object is built,
    // which would report the defaults as a draft (and main.qml's
    // settingsDraft would overwrite the draft the page is about to load).
    property bool ready: false

    // Every change of a draft value is reported (not only the transition
    // to "dirty": main.qml would otherwise keep the first dirty snapshot).
    // differs() is evaluated directly: the `dirty` binding may not have
    // been re-evaluated yet when a change handler runs.
    function touch() {
        if (ready && Prefs.differs(saved, current()))
            edited(current())
    }
    onUnitChanged: touch()
    onHrChanged: touch()
    onHrModeChanged: touch()
    onSexChanged: touch()
    onAgeChanged: touch()
    onWeightChanged: touch()

    function current() {
        return { "unit": unit, "hr": hr, "hrMode": hrMode, "sex": sex, "age": age, "weight": weight }
    }

    Component.onCompleted: {
        Prefs.applyTo(page, Prefs.sanitize(initialDraft ? initialDraft : saved))
        ready = true
        // A draft that differs from the saved settings (the page was reopened
        // with a pending draft) counts as a change right away
        if (dirty)
            edited(current())
    }

    readonly property color colorGrey: "#9a9a9a"
    readonly property real rowHeight: Dims.l(19)
    // Disabled rows stay visible but dimmed and take no input
    readonly property real enabledOpacity: 1.0
    readonly property real disabledOpacity: 0.4

    // Chevron margins like the navigation page's top row
    readonly property real cornerMargin: DeviceSpecs.hasRoundScreen ? Dims.l(8) : Dims.iconButtonMargin

    IconButton {
        id: backButton
        objectName: "backButton"
        iconName: "ios-arrow-back"
        anchors {
            top: parent.top
            left: parent.left
            margins: page.cornerMargin
        }
        onClicked: if (page.pop) page.pop()
    }

    Label {
        id: titleLabel
        objectName: "titleLabel"
        anchors.verticalCenter: backButton.verticalCenter
        anchors.horizontalCenter: parent.horizontalCenter
        font.pixelSize: Dims.l(7)
        font.bold: true
        color: "#ffffff"
        //% "Settings"
        text: qsTrId("id-settings-title")
    }

    Flickable {
        id: list
        objectName: "settingsList"
        clip: true
        anchors {
            top: parent.top
            topMargin: Dims.l(24)
            left: parent.left
            right: parent.right
            bottom: saveButton.top
            bottomMargin: Dims.l(2)
        }
        contentHeight: column.height

        Column {
            id: column
            width: parent.width

            // 1. Length units: m / km or yd / mi
            OptionCycler {
                id: unitRow
                objectName: "unitRow"
                width: parent.width
                height: page.rowHeight
                //% "Length units"
                text: qsTrId("id-settings-unit")
                valueArray: [ "m / km", "yd / mi" ]
                valueFontSize: Dims.l(6)
                currentValue: page.unit === Prefs.UNIT_IMPERIAL ? "yd / mi" : "m / km"
                onValueChanged: page.unit = (value === "yd / mi") ? Prefs.UNIT_IMPERIAL : Prefs.UNIT_METRIC
            }

            // 2. Heart rate / calorie tracking on/off (the long label wraps)
            LabeledSwitch {
                id: hrRow
                objectName: "hrRow"
                width: parent.width
                height: Dims.l(22)
                //% "Heart rate / calorie tracking"
                text: qsTrId("id-settings-hr")
                checked: page.hr
                onCheckedChanged: page.hr = checked
            }

            // 3. Measurement rate: continuous or once a minute. The values
            //    are too long for an OptionCycler's value slot, so the row
            //    shows them as a second line and cycles on tap.
            ListRow {
                id: modeRow
                objectName: "modeRow"
                width: parent.width
                height: Dims.l(22)
                enabled: page.hr
                opacity: page.hr ? page.enabledOpacity : page.disabledOpacity
                onClicked: page.hrMode = (page.hrMode === Prefs.HR_CONTINUOUS)
                                       ? Prefs.HR_PER_MINUTE : Prefs.HR_CONTINUOUS
                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: Dims.l(0.5)
                    Label {
                        font.pixelSize: Dims.l(5)
                        color: page.colorGrey
                        //% "Measurement"
                        text: qsTrId("id-settings-hr-mode")
                    }
                    Row {
                        spacing: Dims.w(2)
                        Label {
                            anchors.verticalCenter: parent.verticalCenter
                            font.pixelSize: Dims.l(6)
                            color: page.colorGrey
                            text: "‹"
                        }
                        Label {
                            objectName: "modeValue"
                            font.pixelSize: Dims.l(6)
                            font.bold: true
                            color: "#ffffff"
                            text: page.hrMode === Prefs.HR_CONTINUOUS
                                  ? qsTrId("id-settings-hr-continuous") : qsTrId("id-settings-hr-minute")
                        }
                        Label {
                            anchors.verticalCenter: parent.verticalCenter
                            font.pixelSize: Dims.l(6)
                            color: page.colorGrey
                            text: "›"
                        }
                    }
                }
            }

            // 4. Sex
            OptionCycler {
                id: sexRow
                objectName: "sexRow"
                width: parent.width
                height: page.rowHeight
                enabled: page.hr
                opacity: page.hr ? page.enabledOpacity : page.disabledOpacity
                //% "Sex"
                text: qsTrId("id-settings-sex")
                valueArray: [ qsTrId("id-settings-male"), qsTrId("id-settings-female") ]
                valueFontSize: Dims.l(6)
                currentValue: page.sex === Prefs.SEX_FEMALE ? qsTrId("id-settings-female") : qsTrId("id-settings-male")
                onValueChanged: page.sex = (value === qsTrId("id-settings-female")) ? Prefs.SEX_FEMALE : Prefs.SEX_MALE
            }

            // 5. Age (IntSelector has no caption of its own: one line above)
            Column {
                id: ageColumn
                objectName: "ageBlock"
                width: parent.width
                opacity: page.hr ? page.enabledOpacity : page.disabledOpacity
                Label {
                    objectName: "ageCaption"
                    anchors.left: parent.left
                    anchors.leftMargin: Dims.w(15)
                    enabled: page.hr
                    font.pixelSize: Dims.l(5)
                    color: page.colorGrey
                    //% "Age"
                    text: qsTrId("id-settings-age")
                }
                IntSelector {
                    id: ageRow
                    objectName: "ageRow"
                    width: parent.width
                    height: Dims.l(20)
                    enabled: page.hr
                    min: Prefs.AGE_MIN
                    max: Prefs.AGE_MAX
                    stepSize: 1
                    //% "years"
                    unitMarker: " " + qsTrId("id-settings-years")
                    value: page.age
                    onValueChanged: page.age = value
                }
            }

            // 6. Body weight + equipment
            Column {
                id: weightColumn
                objectName: "weightBlock"
                width: parent.width
                opacity: page.hr ? page.enabledOpacity : page.disabledOpacity
                Label {
                    objectName: "weightCaption"
                    anchors.left: parent.left
                    anchors.leftMargin: Dims.w(15)
                    enabled: page.hr
                    font.pixelSize: Dims.l(5)
                    color: page.colorGrey
                    //% "Body weight + gear"
                    text: qsTrId("id-settings-weight")
                }
                IntSelector {
                    id: weightRow
                    objectName: "weightRow"
                    width: parent.width
                    height: Dims.l(20)
                    enabled: page.hr
                    min: Prefs.WEIGHT_MIN
                    max: Prefs.WEIGHT_MAX
                    stepSize: 1
                    unitMarker: " kg"
                    value: page.weight
                    onValueChanged: page.weight = value
                }
            }
        }
    }

    // Save: disabled (dimmed) until the draft differs from the saved settings
    TextButton {
        id: saveButton
        objectName: "saveButton"
        anchors {
            bottom: parent.bottom
            horizontalCenter: parent.horizontalCenter
            bottomMargin: Dims.h(4)
        }
        enabled: page.dirty
        opacity: page.dirty ? 1.0 : 0.4
        //% "Save"
        text: qsTrId("id-settings-save")
        onClicked: page.saveRequested()
    }
}
