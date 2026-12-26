/*
    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import "common"

OsdBody {
    property int timeout: 1800
    property var osdValue
    property int osdMaxValue: 100
    property string osdAdditionalText
    property bool showingProgress: false

    value: osdValue
    maximum: osdMaxValue
    progress: showingProgress
}
