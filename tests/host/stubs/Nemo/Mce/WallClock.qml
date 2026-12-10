import QtQuick

// Host-test stand-in for WallClock (updateFrequency: Minute = 1 in the
// copied sources, see run.sh).
QtObject {
    property date time: new Date()
    property int updateFrequency: 0
}
