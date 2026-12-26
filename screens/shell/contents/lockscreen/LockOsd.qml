/*
    SPDX-FileCopyrightText: 2014 Aleix Pol Gonzalez <aleixpol@blue-systems.com>

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import "../common"

Rectangle {
    id: osd

    property int timeout: 1800
    property var osdValue: 0
    property int osdMaxValue: 100
    property string icon
    property bool showingProgress: false

    objectName: "onScreenDisplay"
    visible: false
    width: 380
    height: 76
    radius: 20
    color: "#e6181818"

    function show() {
        osd.visible = true;
        away.restart();
    }

    Timer {
        id: away
        interval: osd.timeout
        onTriggered: osd.visible = false
    }

    OsdBody {
        anchors.fill: parent
        anchors.margins: 16
        value: osd.osdValue
        maximum: osd.osdMaxValue
        icon: osd.icon
        progress: osd.showingProgress
    }
}
