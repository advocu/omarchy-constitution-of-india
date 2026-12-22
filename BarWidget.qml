import QtQuick
import qs.Ui

BarWidget {
    id: root
    moduleName: "io.github.advocu.constitution-of-india"

    readonly property bool opened: panelLoader.item ? panelLoader.item.opened === true : false
    readonly property bool popoutSwitchClosing: panelLoader.item ? panelLoader.item.popoutSwitchClosing === true : false

    function open() {
        if (panelLoader.item) panelLoader.item.open()
    }

    function close() {
        if (panelLoader.item) panelLoader.item.close()
    }

    function toggle() {
        if (panelLoader.item) panelLoader.item.toggle()
    }

    function closeForPopoutSwitch() {
        if (panelLoader.item) panelLoader.item.closeForPopoutSwitch()
    }

    function injectPanel() {
        if (!panelLoader.item) return
        panelLoader.item.bar = root.bar
        panelLoader.item.anchorItem = button
        panelLoader.item.hostWidget = root
    }

    implicitWidth: button.implicitWidth
    implicitHeight: button.implicitHeight
    onBarChanged: injectPanel()

    Loader {
        id: panelLoader
        active: true
        source: Qt.resolvedUrl("Panel.qml")
        visible: false
        onLoaded: {
            root.injectPanel()
            Qt.callLater(root.injectPanel)
        }
    }

    WidgetButton {
        id: button
        anchors.fill: parent
        bar: root.bar
        text: ""
        labelVisible: false
        hasVisualContent: true
        fixedWidth: Math.max(20, Math.round(button.barSize * 0.84))
        tooltipText: "Constitution of India"
        onPressed: function(buttonCode) {
            if (buttonCode === Qt.LeftButton) root.toggle()
        }

        // Closed bound book with a spine line and two short cover lines.
        Canvas {
            id: iconCanvas
            anchors.centerIn: parent
            width: Math.max(14, Math.round(button.barSize * 0.56))
            height: width
            scale: button.pressScale
            antialiasing: true

            readonly property color strokeColor: button.active && button.useActiveColor
                ? button.activeColor : button.foreground

            onStrokeColorChanged: requestPaint()
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()

            onPaint: {
                var ctx = getContext("2d")
                ctx.reset()
                ctx.scale(width / 24, height / 24)
                ctx.strokeStyle = strokeColor
                ctx.fillStyle = strokeColor
                ctx.lineCap = "round"
                ctx.lineJoin = "round"
                ctx.lineWidth = 1.8

                // Closed book cover outline
                ctx.beginPath()
                ctx.moveTo(6, 3.5)
                ctx.lineTo(18.5, 3.5)
                ctx.quadraticCurveTo(19.5, 3.5, 19.5, 4.5)
                ctx.lineTo(19.5, 19.5)
                ctx.quadraticCurveTo(19.5, 20.5, 18.5, 20.5)
                ctx.lineTo(6, 20.5)
                ctx.quadraticCurveTo(4.5, 20.5, 4.5, 19)
                ctx.lineTo(4.5, 5)
                ctx.quadraticCurveTo(4.5, 3.5, 6, 3.5)
                ctx.closePath()
                ctx.stroke()

                // Bound spine line
                ctx.beginPath()
                ctx.moveTo(8, 3.5)
                ctx.lineTo(8, 20.5)
                ctx.stroke()

                // Two short cover lines
                ctx.lineWidth = 1.5
                ctx.beginPath()
                ctx.moveTo(11, 9)
                ctx.lineTo(16.5, 9)
                ctx.moveTo(11, 13)
                ctx.lineTo(15, 13)
                ctx.stroke()
            }
        }
    }
}
