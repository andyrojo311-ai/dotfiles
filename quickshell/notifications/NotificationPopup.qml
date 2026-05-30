import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Notifications
import Quickshell.Wayland

Scope {
    id: root

    readonly property int topOffsetPercent: 6
    readonly property int leftMargin: 24
    readonly property int notifWidth: 360
    readonly property int notifSpacing: 10
    readonly property int defaultTimeout: 5000
    readonly property int criticalTimeout: 10000

    NotificationServer {
        id: notifServer
        actionsSupported: true
        bodyMarkupSupported: true
        bodyImagesSupported: true
        bodyHyperlinksSupported: false
        imageSupported: true
        keepOnReload: true
        onNotification: (n) => { n.tracked = true; }
    }

    readonly property var tracked: notifServer.trackedNotifications

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: panel
            required property ShellScreen modelData
            screen: modelData

            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "notifications"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            WlrLayershell.exclusionMode: ExclusionMode.Ignore

            anchors { top: true; left: true; bottom: true }
            implicitWidth: root.notifWidth + root.leftMargin + 40
            color: "transparent"

            mask: Region {
                x: column.x
                y: column.y
                width: notifRepeater.count > 0 ? root.notifWidth : 0
                height: {
                    column.layoutTrigger;
                    let h = 0;
                    for (let i = 0; i < column.children.length; i++) {
                        const c = column.children[i];
                        if (c && c.isNotifItem === true && c.height > 0)
                            h += c.height + root.notifSpacing;
                    }
                    return Math.max(0, h - root.notifSpacing);
                }
            }

            Item {
                id: column
                anchors.left: parent.left
                anchors.leftMargin: root.leftMargin
                anchors.top: parent.top
                anchors.topMargin: parent.height * root.topOffsetPercent / 100
                width: root.notifWidth
                height: parent.height - anchors.topMargin
                property int layoutTrigger: 0

                Repeater {
                    id: notifRepeater
                    model: root.tracked
                    onItemAdded: column.layoutTrigger++
                    onItemRemoved: column.layoutTrigger++
                    delegate: NotifItem {
                        required property var modelData
                        required property int index
                        notification: modelData
                        width: root.notifWidth
                        itemIndex: index
                        onHeightChanged: column.layoutTrigger++
                    }
                }
            }
        }
    }

    component NotifItem: Item {
        id: notif

        property var notification: null
        property int itemIndex: 0
        readonly property bool isNotifItem: true
        readonly property int urgency: notification ? notification.urgency : 1

        readonly property string urgencyLabel: {
            if (urgency === 2) return "CRITICAL";
            if (urgency === 0) return "INFO";
            return "NOTICE";
        }

        y: {
            let acc = 0;
            if (!parent) return 0;
            for (let i = 0; i < parent.children.length; i++) {
                const c = parent.children[i];
                if (c === notif) break;
                if (c && c.isNotifItem === true) acc += c.height + root.notifSpacing;
            }
            return acc;
        }

        Behavior on y { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }

        implicitHeight: card.implicitHeight
        height: implicitHeight
        state: "entering"

        states: [
            State { name: "entering"; PropertyChanges { target: card; cardOpacity: 0; xOffset: -40 } },
            State { name: "visible";  PropertyChanges { target: card; cardOpacity: 1; xOffset: 0  } },
            State { name: "closing";  PropertyChanges { target: card; cardOpacity: 0; xOffset: 30 } }
        ]

        transitions: [
            Transition {
                from: "entering"; to: "visible"
                ParallelAnimation {
                    NumberAnimation { target: card; property: "xOffset";     duration: 360; easing.type: Easing.OutCubic }
                    NumberAnimation { target: card; property: "cardOpacity"; duration: 240 }
                }
            },
            Transition {
                from: "visible"; to: "closing"
                SequentialAnimation {
                    NumberAnimation { target: card; property: "xShake"; from: 0;  to: 6;  duration: 50 }
                    NumberAnimation { target: card; property: "xShake"; from: 6;  to: -4; duration: 50 }
                    NumberAnimation { target: card; property: "xShake"; from: -4; to: 0;  duration: 50 }
                    ParallelAnimation {
                        NumberAnimation { target: card; property: "xOffset";     duration: 280; easing.type: Easing.InCubic }
                        NumberAnimation { target: card; property: "cardOpacity"; duration: 280 }
                    }
                    ScriptAction { script: { if (notif.notification) notif.notification.dismiss(); } }
                }
            }
        ]

        Timer {
            id: closeTimer
            running: notif.state === "visible"
            repeat: false
            interval: {
                if (!notif.notification) return root.defaultTimeout;
                const t = notif.notification.expireTimeout;
                if (t < 0 || t === 0) return notif.urgency === 2 ? root.criticalTimeout : root.defaultTimeout;
                return t;
            }
            onTriggered: notif.state = "closing"
        }

        Component.onCompleted: Qt.callLater(() => { if (notif.state === "entering") notif.state = "visible"; })

        Item {
            id: card
            property real xOffset: 0
            property real xShake: 0
            property real cardOpacity: 0

            x: xOffset + xShake
            opacity: cardOpacity
            width: parent.width
            implicitHeight: innermost.implicitHeight + 28
            height: implicitHeight

            // 6 border rings exactly as they were

            Canvas {
                anchors.fill: parent
                z: 1
                renderTarget: Canvas.Image
                renderStrategy: Canvas.Immediate
                onWidthChanged: requestPaint()
                onHeightChanged: requestPaint()
                Component.onCompleted: requestPaint()
                onPaint: {
                    const ctx = getContext("2d");
                    ctx.reset();
                    ctx.imageSmoothingEnabled = false;
                    const W = Math.floor(width);
                    const H = Math.floor(height);

                    const D = "#2d102d", G = "#6b9972", C = "#fffbee";

                    const S = 2; // scale factor — every "pixel" is now S×S screen pixels

                    function p(x, y, col) {
                        const px = x*S, py = y*S;
                        if (px < 0 || py < 0 || px >= W || py >= H) return;
                        ctx.fillStyle = col;
                        ctx.fillRect(px, py, S, S);
                    }

                    function sym(x, y, col) {
                        p(x,             y,             col);
                        p(W/S-1-x,       y,             col);
                        p(x,             H/S-1-y,       col);
                        p(W/S-1-x,       H/S-1-y,       col);
                    }

                    sym(4,0,D); sym(5,0,D); sym(6,0,D); sym(7,0,D);
                    sym(2,1,D); sym(3,1,D); sym(4,1,G); sym(5,1,G); sym(6,1,G); sym(7,1,G);
                    sym(1,2,D); sym(2,2,G); sym(3,2,G); sym(4,2,G); sym(5,2,G); sym(6,2,G); sym(7,2,G);
                    sym(1,3,D); sym(2,3,G); sym(3,3,G); sym(4,3,C); sym(5,3,C); sym(6,3,C); sym(7,3,C);
                    sym(0,4,D); sym(1,4,G); sym(2,4,G); sym(3,4,C); sym(4,4,C); sym(5,4,C); sym(6,4,C); sym(7,4,C);
                    sym(0,5,D); sym(1,5,G); sym(2,5,G); sym(3,5,C); sym(4,5,C); sym(5,5,C); sym(6,5,G); sym(7,5,G);
                    sym(0,6,D); sym(1,6,G); sym(2,6,G); sym(3,6,C); sym(4,6,C); sym(5,6,G); sym(6,6,G); sym(7,6,G);
                    sym(0,7,D); sym(1,7,G); sym(2,7,G); sym(3,7,C); sym(4,7,C); sym(5,7,G); sym(6,7,G); sym(7,7,D);

                    const cs = 8*S; // corner size in screen px
                    const ew = W - cs*2;
                    const eh = H - cs*2;

                    // Top edge
                    ctx.fillStyle = D; ctx.fillRect(cs, 0,    ew, S);
                    ctx.fillStyle = G; ctx.fillRect(cs, S,    ew, S*2);
                    ctx.fillStyle = C; ctx.fillRect(cs, S*3,  ew, S*2);
                    ctx.fillStyle = G; ctx.fillRect(cs, S*5,  ew, S*2);
                    ctx.fillStyle = D; ctx.fillRect(cs, S*7,  ew, S);

                    // Bottom edge
                    ctx.fillStyle = D; ctx.fillRect(cs, H-S,    ew, S);
                    ctx.fillStyle = G; ctx.fillRect(cs, H-S*3,  ew, S*2);
                    ctx.fillStyle = C; ctx.fillRect(cs, H-S*5,  ew, S*2);
                    ctx.fillStyle = G; ctx.fillRect(cs, H-S*7,  ew, S*2);
                    ctx.fillStyle = D; ctx.fillRect(cs, H-S*8,  ew, S);

                    // Left edge
                    ctx.fillStyle = D; ctx.fillRect(0,    cs, S,    eh);
                    ctx.fillStyle = G; ctx.fillRect(S,    cs, S*2,  eh);
                    ctx.fillStyle = C; ctx.fillRect(S*3,  cs, S*2,  eh);
                    ctx.fillStyle = G; ctx.fillRect(S*5,  cs, S*2,  eh);
                    ctx.fillStyle = D; ctx.fillRect(S*7,  cs, S,    eh);

                    // Right edge
                    ctx.fillStyle = D; ctx.fillRect(W-S,    cs, S,   eh);
                    ctx.fillStyle = G; ctx.fillRect(W-S*3,  cs, S*2, eh);
                    ctx.fillStyle = C; ctx.fillRect(W-S*5,  cs, S*2, eh);
                    ctx.fillStyle = G; ctx.fillRect(W-S*7,  cs, S*2, eh);
                    ctx.fillStyle = D; ctx.fillRect(W-S*8,  cs, S,   eh);
                }
            }
            // Checkerboard content area
            Rectangle {
                id: innermost
                anchors.fill: parent
                anchors.margins: 16
                color: "#4ab8c4"
                clip: true
                z: 6
                implicitHeight: contentCol.implicitHeight + 16

                Canvas {
                    anchors.fill: parent
                    z: 0
                    renderStrategy: Canvas.Immediate
                    renderTarget: Canvas.FramebufferObject
                    onWidthChanged: requestPaint()
                    onHeightChanged: requestPaint()
                    Component.onCompleted: requestPaint()
                    onPaint: {
                        const ctx = getContext("2d");
                        ctx.reset();
                        const s = 8;
                        for (let r = 0; r < Math.ceil(height/s); r++)
                            for (let c = 0; c < Math.ceil(width/s); c++) {
                                ctx.fillStyle = (r+c)%2===0 ? "#7aeedd" : "#4ab8c4";
                                ctx.fillRect(c*s, r*s, s, s);
                            }
                    }
                }

                ColumnLayout {
                    id: contentCol
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    anchors.topMargin: 8
                    spacing: 4
                    z: 1

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6

                        Rectangle {
                            Layout.preferredWidth: urgLabel.implicitWidth + 10
                            Layout.preferredHeight: 14
                            color: "#2d102d"
                            Text {
                                id: urgLabel
                                anchors.centerIn: parent
                                text: notif.urgencyLabel
                                color: "#7aeedd"
                                font.family: "Press Start 2P"
                                font.pixelSize: 8
                                font.letterSpacing: 2
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            text: notif.notification ? (notif.notification.appName || "SYSTEM").toUpperCase() : "SYSTEM"
                            color: "#2d102d"
                            font.family: "Press Start 2P"
                            font.pixelSize: 8
                            font.letterSpacing: 2
                            elide: Text.ElideRight
                        }

                        Text {
                            text: {
                                const d = new Date();
                                const p = n => String(n).padStart(2,'0');
                                return p(d.getHours()) + ":" + p(d.getMinutes());
                            }
                            color: "#2d102d"
                            font.family: "Press Start 2P"
                            font.pixelSize: 8
                        }

                        Rectangle {
                            Layout.preferredWidth: 16
                            Layout.preferredHeight: 14
                            color: closeMouse.containsMouse ? "#2d102d" : "transparent"
                            border.color: "#2d102d"
                            border.width: 1
                            Behavior on color { ColorAnimation { duration: 120 } }
                            Text {
                                anchors.centerIn: parent
                                text: "✕"
                                color: closeMouse.containsMouse ? "#7aeedd" : "#2d102d"
                                font.pixelSize: 9
                                Behavior on color { ColorAnimation { duration: 120 } }
                            }
                            MouseArea {
                                id: closeMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: notif.state = "closing"
                            }
                        }
                    }

                    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: "#2d102d"; opacity: 0.4 }

                    Text {
                        Layout.fillWidth: true
                        text: notif.notification ? notif.notification.summary : ""
                        color: "#2d102d"
                        font.family: "Press Start 2P"
                        font.pixelSize: 13
                        font.weight: Font.Medium
                        wrapMode: Text.WordWrap
                        maximumLineCount: 2
                        elide: Text.ElideRight
                        visible: text.length > 0
                    }

                    Text {
                        Layout.fillWidth: true
                        text: notif.notification ? notif.notification.body : ""
                        color: "#2d102d"
                        font.family: "Press Start 2P"
                        font.pixelSize: 11
                        wrapMode: Text.WordWrap
                        maximumLineCount: 4
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                        visible: text.length > 0
                        lineHeight: 1.4
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6
                        visible: actionRepeater.count > 0
                        Repeater {
                            id: actionRepeater
                            model: notif.notification ? notif.notification.actions : null
                            delegate: Rectangle {
                                required property var modelData
                                Layout.preferredHeight: 22
                                Layout.preferredWidth: actionText.implicitWidth + 16
                                color: actMouse.containsMouse ? "#2d102d" : "transparent"
                                border.color: "#2d102d"
                                border.width: 1
                                Behavior on color { ColorAnimation { duration: 120 } }
                                Text {
                                    id: actionText
                                    anchors.centerIn: parent
                                    text: "▸ " + (modelData && modelData.text ? modelData.text : "").toUpperCase()
                                    color: actMouse.containsMouse ? "#7aeedd" : "#2d102d"
                                    font.family: "Press Start 2P"
                                    font.pixelSize: 9
                                    font.letterSpacing: 1.5
                                    Behavior on color { ColorAnimation { duration: 120 } }
                                }
                                MouseArea {
                                    id: actMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: { if (modelData && modelData.invoke) modelData.invoke(); notif.state = "closing"; }
                                }
                            }
                        }
                    }

                    Item { Layout.preferredHeight: 40 }
                }

                // HP/PP stat block — bottom right like the reference
                Column {
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.margins: 6
                    spacing: 2
                    z: 2

                    function pad4(n) { return String(Math.min(Math.floor(n), 9999)).padStart(4, '0'); }

                    readonly property real fileSizeMB: {
                        if (!notif.notification) return 0;
                        const body = notif.notification.body || "";
                        return body.length / 10.0;
                    }
                    readonly property int currentHour: new Date().getHours()

                    Repeater {
                        model: [
                            { label: "HP", value: parent.pad4(parent.fileSizeMB) },
                            { label: "PP", value: parent.pad4(parent.currentHour * 100) }
                        ]
                        delegate: Row {
                            required property var modelData
                            spacing: 2

                            Rectangle {
                                width: 36; height: 28
                                color: "#2d102d"
                                Text {
                                    anchors.centerIn: parent
                                    text: modelData.label
                                    color: "#6b9972"
                                    font.family: "Press Start 2P"
                                    font.pixelSize: 14
                                    font.bold: true
                                }
                            }

                            Row {
                                spacing: 2
                                Repeater {
                                    model: 4
                                    delegate: Rectangle {
                                        required property int index
                                        width: 20; height: 28
                                        color: "#fffbee"
                                        border.color: "#2d102d"
                                        border.width: 2

                                        Canvas {
                                            anchors.centerIn: parent
                                            width: 12; height: 19
                                            property string digit: modelData.value.charAt(index)
                                            onDigitChanged: requestPaint()
                                            Component.onCompleted: requestPaint()
                                            onPaint: {
                                                const ctx = getContext("2d");
                                                ctx.reset();
                                                const _ = 0, X = 1;
                                                const digits = {
                                                    "0": [
                                                        [_,_,X,X,X,X,X,X,X,X,X,_],
                                                        [X,X,X,_,_,_,_,_,_,X,X,X],
                                                        [X,X,X,_,_,_,_,_,_,X,X,X],
                                                        [X,X,_,_,_,X,X,X,_,_,_,X],
                                                        [X,X,_,_,_,X,X,X,_,_,_,X],
                                                        [X,X,_,_,_,X,X,X,_,_,_,X],
                                                        [X,X,_,_,_,X,X,X,_,_,_,X],
                                                        [X,X,_,_,_,X,X,X,_,_,_,X],
                                                        [X,X,_,_,_,X,X,X,_,_,_,X],
                                                        [X,X,_,_,_,X,X,X,_,_,_,X],
                                                        [X,X,_,_,_,X,X,X,_,_,_,X],
                                                        [X,X,_,_,_,X,X,X,_,_,_,X],
                                                        [X,X,_,_,_,X,X,X,_,_,_,X],
                                                        [X,X,_,_,_,X,X,X,_,_,_,X],
                                                        [X,X,_,_,_,X,X,X,_,_,_,X],
                                                        [X,X,_,_,_,X,X,X,_,_,_,X],
                                                        [X,X,X,_,_,_,_,_,_,X,X,X],
                                                        [X,X,X,_,_,_,_,_,_,X,X,X],
                                                        [_,_,X,X,X,X,X,X,X,X,X,_],
                                                    ],
                                                    "1": [
                                                        [_,_,X,X,X,X,X,X,X,_,_,_],
                                                        [_,_,X,_,_,_,_,_,X,_,_,_],
                                                        [_,_,X,_,_,_,_,_,X,_,_,_],
                                                        [_,_,X,X,X,_,_,_,X,_,_,_],
                                                        [_,_,_,X,X,_,_,_,X,_,_,_],
                                                        [_,_,_,X,X,_,_,_,X,_,_,_],
                                                        [_,_,_,X,X,_,_,_,X,_,_,_],
                                                        [_,_,_,X,X,_,_,_,X,_,_,_],
                                                        [_,_,_,X,X,_,_,_,X,_,_,_],
                                                        [_,_,_,X,X,_,_,_,X,_,_,_],
                                                        [_,_,_,X,X,_,_,_,X,_,_,_],
                                                        [_,_,_,X,X,_,_,_,X,_,_,_],
                                                        [_,_,_,X,X,_,_,_,X,_,_,_],
                                                        [_,_,_,X,X,_,_,_,X,_,_,_],
                                                        [_,_,_,X,X,_,_,_,X,_,_,_],
                                                        [X,X,X,X,X,_,_,_,X,X,X,X],
                                                        [X,X,_,_,_,_,_,_,_,_,_,X],
                                                        [X,X,_,_,_,_,_,_,_,_,_,X],
                                                        [X,X,X,X,X,X,X,X,X,X,X,X],
                                                    ],
                                                    "2": [
                                                        [_,_,X,X,X,X,X,X,X,X,X,_],
                                                        [X,X,X,_,_,_,_,_,_,X,X,X],
                                                        [X,X,X,_,_,_,_,_,_,X,X,X],
                                                        [X,X,_,_,_,X,X,X,_,_,_,X],
                                                        [X,X,_,_,_,X,X,X,_,_,_,X],
                                                        [X,X,_,_,_,X,X,X,_,_,_,X],
                                                        [X,X,_,_,_,X,X,X,_,_,_,X],
                                                        [X,X,X,X,X,X,_,_,_,X,X,_],
                                                        [X,X,X,X,X,X,_,_,_,X,X,_],
                                                        [_,_,_,X,X,_,_,_,X,_,_,_],
                                                        [X,X,X,_,_,_,X,X,_,_,_,_],
                                                        [X,X,X,_,_,_,X,X,_,_,_,_],
                                                        [X,X,_,_,_,X,_,_,_,_,_,_],
                                                        [X,X,_,_,_,X,X,X,X,X,X,X],
                                                        [X,X,_,_,_,X,X,X,X,X,X,X],
                                                        [X,X,_,_,_,X,X,X,_,_,_,X],
                                                        [X,X,_,_,_,_,_,_,_,_,_,X],
                                                        [X,X,_,_,_,_,_,_,_,_,_,X],
                                                        [X,X,X,X,X,X,X,X,X,X,X,X],
                                                    ],
                                                    "3": [
                                                        [_,_,X,X,X,X,X,X,X,X,X,_],
                                                        [X,X,X,_,_,_,_,_,_,X,X,X],
                                                        [X,X,X,_,_,_,_,_,_,X,X,X],
                                                        [X,X,_,_,_,X,X,X,_,_,_,X],
                                                        [X,X,_,_,_,X,X,X,_,_,_,X],
                                                        [X,X,_,_,_,X,X,X,_,_,_,X],
                                                        [X,X,X,X,X,X,X,X,_,_,_,X],
                                                        [_,_,_,X,X,_,_,_,_,X,X,X],
                                                        [_,_,_,X,X,_,_,_,_,X,X,X],
                                                        [X,X,X,X,X,X,X,X,_,_,_,X],
                                                        [X,X,_,_,_,X,X,X,_,_,_,X],
                                                        [X,X,_,_,_,X,X,X,_,_,_,X],
                                                        [X,X,_,_,_,X,X,X,_,_,_,X],
                                                        [X,X,_,_,_,X,X,X,_,_,_,X],
                                                        [X,X,_,_,_,X,X,X,_,_,_,X],
                                                        [X,X,_,_,_,X,X,X,_,_,_,X],
                                                        [X,X,X,_,_,_,_,_,_,X,X,X],
                                                        [X,X,X,_,_,_,_,_,_,X,X,X],
                                                        [_,_,X,X,X,X,X,X,X,X,X,_],
                                                    ],
                                                    "4": [
                                                        [_,_,_,_,_,_,X,X,X,X,X,X],
                                                        [_,_,_,_,_,X,X,X,_,_,_,X],
                                                        [_,_,_,_,_,X,X,X,_,_,_,X],
                                                        [_,_,_,X,X,X,_,_,_,_,_,X],
                                                        [_,_,X,X,X,_,_,_,_,_,_,X],
                                                        [_,_,X,X,X,_,_,_,_,_,_,X],
                                                        [X,X,X,_,_,_,X,X,_,_,_,X],
                                                        [X,X,_,_,_,X,X,X,_,_,_,X],
                                                        [X,X,_,_,_,X,X,X,_,_,_,X],
                                                        [X,X,_,_,_,X,X,X,_,_,_,X],
                                                        [X,X,_,_,_,X,X,X,_,_,_,X],
                                                        [X,X,_,_,_,X,X,X,_,_,_,X],
                                                        [X,X,_,_,_,X,X,X,_,_,_,X],
                                                        [X,X,_,_,_,_,_,_,_,_,_,X],
                                                        [X,X,_,_,_,_,_,_,_,_,_,X],
                                                        [X,X,X,X,X,X,X,X,_,_,_,X],
                                                        [_,_,_,_,_,_,X,X,_,_,_,X],
                                                        [_,_,_,_,_,_,X,X,_,_,_,X],
                                                        [_,_,_,_,_,_,X,X,X,X,X,X],
                                                    ],
                                                    "5": [
                                                        [X,X,X,X,X,X,X,X,X,X,X,X],
                                                        [X,X,_,_,_,_,_,_,_,_,_,X],
                                                        [X,X,_,_,_,_,_,_,_,_,_,X],
                                                        [X,X,_,_,_,X,X,X,X,X,X,X],
                                                        [X,X,_,_,_,X,X,X,_,_,_,_],
                                                        [X,X,_,_,_,X,X,X,_,_,_,_],
                                                        [X,X,_,_,_,X,X,X,X,X,X,_],
                                                        [X,X,_,_,_,_,_,_,_,X,X,X],
                                                        [X,X,_,_,_,_,_,_,_,X,X,X],
                                                        [X,X,X,X,X,X,X,X,_,_,_,X],
                                                        [X,X,_,_,_,X,X,X,_,_,_,X],
                                                        [X,X,_,_,_,X,X,X,_,_,_,X],
                                                        [X,X,_,_,_,X,X,X,_,_,_,X],
                                                        [X,X,_,_,_,X,X,X,_,_,_,X],
                                                        [X,X,_,_,_,X,X,X,_,_,_,X],
                                                        [X,X,_,_,_,X,X,X,_,_,_,X],
                                                        [X,X,X,_,_,_,_,_,_,X,X,X],
                                                        [X,X,X,_,_,_,_,_,_,X,X,X],
                                                        [_,_,X,X,X,X,X,X,X,X,X,_],
                                                    ],
                                                    "6": [
                                                        [_,_,X,X,X,X,X,X,X,X,X,_],
                                                        [X,X,X,_,_,_,_,_,_,X,X,X],
                                                        [X,X,X,_,_,_,_,_,_,X,X,X],
                                                        [X,X,_,_,_,X,X,X,_,_,_,X],
                                                        [X,X,_,_,_,X,X,X,X,X,X,X],
                                                        [X,X,_,_,_,X,X,X,X,X,X,X],
                                                        [X,X,_,_,_,X,X,X,X,_,_,_],
                                                        [X,X,_,_,_,_,_,_,_,X,X,X],
                                                        [X,X,_,_,_,_,_,_,_,X,X,X],
                                                        [X,X,_,_,_,X,X,X,_,_,_,X],
                                                        [X,X,_,_,_,X,X,X,_,_,_,X],
                                                        [X,X,_,_,_,X,X,X,_,_,_,X],
                                                        [X,X,_,_,_,X,X,X,_,_,_,X],
                                                        [X,X,_,_,_,X,X,X,_,_,_,X],
                                                        [X,X,_,_,_,X,X,X,_,_,_,X],
                                                        [X,X,_,_,_,X,X,X,_,_,_,X],
                                                        [X,X,X,_,_,_,_,_,_,X,X,X],
                                                        [X,X,X,_,_,_,_,_,_,X,X,X],
                                                        [_,_,X,X,X,X,X,X,X,X,X,_],
                                                    ],
                                                    "7": [
                                                        [X,X,X,X,X,X,X,X,X,X,X,X],
                                                        [X,X,_,_,_,_,_,_,_,_,_,X],
                                                        [X,X,_,_,_,_,_,_,_,_,_,X],
                                                        [X,X,_,_,_,X,X,X,_,_,_,X],
                                                        [X,X,_,_,_,X,X,X,_,_,_,X],
                                                        [X,X,_,_,_,X,X,X,_,_,_,X],
                                                        [X,X,X,X,X,X,X,X,_,_,_,X],
                                                        [_,_,_,X,X,X,_,_,_,X,X,X],
                                                        [_,_,_,X,X,X,_,_,_,X,X,X],
                                                        [_,_,_,X,X,_,_,_,X,_,_,_],
                                                        [_,_,_,X,X,_,_,_,X,_,_,_],
                                                        [_,_,_,X,X,_,_,_,X,_,_,_],
                                                        [_,_,_,X,X,_,_,_,X,_,_,_],
                                                        [_,_,_,X,X,_,_,_,X,_,_,_],
                                                        [_,_,_,X,X,_,_,_,X,_,_,_],
                                                        [_,_,_,X,X,_,_,_,X,_,_,_],
                                                        [_,_,_,X,X,_,_,_,X,_,_,_],
                                                        [_,_,_,X,X,_,_,_,X,_,_,_],
                                                        [_,_,_,X,X,X,X,X,X,_,_,_],
                                                    ],
                                                    "8": [
                                                        [_,_,X,X,X,X,X,X,X,X,X,_],
                                                        [X,X,X,_,_,_,_,_,_,X,X,X],
                                                        [X,X,X,_,_,_,_,_,_,X,X,X],
                                                        [X,X,_,_,_,X,X,X,_,_,_,X],
                                                        [X,X,_,_,_,X,X,X,_,_,_,X],
                                                        [X,X,_,_,_,X,X,X,_,_,_,X],
                                                        [X,X,_,_,_,X,X,X,_,_,_,X],
                                                        [X,X,X,_,_,_,_,_,_,X,X,X],
                                                        [X,X,X,_,_,_,_,_,_,X,X,X],
                                                        [X,X,_,_,_,X,X,X,_,_,_,X],
                                                        [X,X,_,_,_,X,X,X,_,_,_,X],
                                                        [X,X,_,_,_,X,X,X,_,_,_,X],
                                                        [X,X,_,_,_,X,X,X,_,_,_,X],
                                                        [X,X,_,_,_,X,X,X,_,_,_,X],
                                                        [X,X,_,_,_,X,X,X,_,_,_,X],
                                                        [X,X,_,_,_,X,X,X,_,_,_,X],
                                                        [X,X,X,_,_,_,_,_,_,X,X,X],
                                                        [X,X,X,_,_,_,_,_,_,X,X,X],
                                                        [_,_,X,X,X,X,X,X,X,X,X,_],
                                                    ],
                                                    "9": [
                                                        [_,_,X,X,X,X,X,X,X,X,X,_],
                                                        [X,X,X,_,_,_,_,_,_,X,X,X],
                                                        [X,X,X,_,_,_,_,_,_,X,X,X],
                                                        [X,X,_,_,_,X,X,X,_,_,_,X],
                                                        [X,X,_,_,_,X,X,X,_,_,_,X],
                                                        [X,X,_,_,_,X,X,X,_,_,_,X],
                                                        [X,X,_,_,_,X,X,X,_,_,_,X],
                                                        [X,X,_,_,_,X,X,X,_,_,_,X],
                                                        [X,X,_,_,_,X,X,X,_,_,_,X],
                                                        [X,X,X,_,_,_,_,_,_,_,_,X],
                                                        [_,_,_,X,X,X,X,X,_,_,_,X],
                                                        [_,_,_,X,X,X,X,X,_,_,_,X],
                                                        [X,X,X,X,X,X,X,X,_,_,_,X],
                                                        [X,X,_,_,_,X,X,X,_,_,_,X],
                                                        [X,X,_,_,_,X,X,X,_,_,_,X],
                                                        [X,X,_,_,_,X,X,X,_,_,_,X],
                                                        [X,X,X,_,_,_,_,_,_,X,X,X],
                                                        [X,X,X,_,_,_,_,_,_,X,X,X],
                                                        [_,_,X,X,X,X,X,X,X,X,X,_],
                                                    ],
                                                };
                                                const map = digits[digit] || digits["0"];
                                                ctx.fillStyle = "#2d102d";
                                                for (let r = 0; r < map.length; r++)
                                                    for (let c = 0; c < map[r].length; c++)
                                                        if (map[r][c]) ctx.fillRect(c, r, 1, 1);
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                Rectangle {
                    anchors.left: parent.left; anchors.right: parent.right; anchors.bottom: parent.bottom
                    height: 2; color: "#2d102d"; opacity: 0.3; z: 2
                    Rectangle {
                        id: progressBar
                        anchors.left: parent.left; anchors.top: parent.top; anchors.bottom: parent.bottom
                        width: parent.width; color: "#2d102d"
                        NumberAnimation on width {
                            from: progressBar.parent.width; to: 0
                            duration: closeTimer.interval
                            running: notif.state === "visible"
                        }
                    }
                }
            }



            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.MiddleButton
                propagateComposedEvents: true
                onEntered: closeTimer.stop()
                onExited: { if (notif.state === "visible") closeTimer.restart(); }
                onClicked: (m) => { if (m.button === Qt.MiddleButton) notif.state = "closing"; }
            }
        }
    }
}
