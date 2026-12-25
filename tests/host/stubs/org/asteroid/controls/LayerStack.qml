import QtQuick

// Host-test stand-in for the LayerStack: instantiates pushed pages with the
// properties the real C++ type provides (depth, pop) and keeps the layer
// list, so main.qml's Connections/leave logic is exercised. The first page
// is instantiated like the real one does (1.5.0: the track list carries the
// stop button and the questions of the hike).
Item {
    property Component firstPage
    property Item firstPageItem: null
    property var layers: []
    property var currentLayer: null
    width: parent ? parent.width : 0
    height: parent ? parent.height : 0

    Component.onCompleted: {
        if (firstPage)
            firstPageItem = firstPage.createObject(this, {
                "width": Qt.binding(function() { return width }),
                "height": Qt.binding(function() { return height }) })
    }

    function push(component) {
        var page = component.createObject(this, {
            "width": width,
            "height": height,
            "depth": layers.length,
            "pop": function() { popLayer() }
        })
        layers.push(page)
        layers = layers
        currentLayer = page
        return page
    }

    // The real LayerStack's pop(layer): removes exactly this layer without
    // an animation (2.1.0: the detail page makes room for the navigation
    // page). Without an argument: the top one.
    function pop(layer) {
        if (layers.length === 0)
            return null
        if (layer === undefined || layer === null)
            layer = layers[layers.length - 1]
        var idx = layers.indexOf(layer)
        if (idx < 0)
            return null
        layers.splice(idx, 1)
        layers = layers
        currentLayer = layers.length > 0 ? layers[layers.length - 1] : null
        layer.destroy()
        return layer
    }

    function popLayer() {
        return pop(layers.length > 0 ? layers[layers.length - 1] : null)
    }
}
