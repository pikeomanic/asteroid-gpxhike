import QtQuick

// Host-test stand-in for the LayerStack: instantiates pushed pages with the
// properties the real C++ type provides (depth, pop) and keeps the layer
// list, so main.qml's Connections/leave logic is exercised.
Item {
    property Component firstPage
    property var layers: []
    property var currentLayer: null
    width: parent ? parent.width : 0
    height: parent ? parent.height : 0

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

    function popLayer() {
        if (layers.length === 0)
            return null
        var page = layers.pop()
        layers = layers
        currentLayer = layers.length > 0 ? layers[layers.length - 1] : null
        page.destroy()
        return page
    }
}
