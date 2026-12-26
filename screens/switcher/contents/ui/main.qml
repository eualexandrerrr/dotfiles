/*
    SPDX-FileCopyrightText: 2020 Chris Holland <zrenfire@gmail.com>
    SPDX-FileCopyrightText: 2023 Nate Graham <nate@kde.org>

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import org.kde.kirigami as Kirigami
import org.kde.kwin as KWin
import org.kde.plasma.core as PlasmaCore
import "../common"

KWin.TabBoxSwitcher {
    id: tabBox

    Instantiator {
        active: tabBox.visible
        delegate: PlasmaCore.Dialog {
            location: PlasmaCore.Types.Floating
            visible: true
            flags: Qt.ToolTip | Qt.X11BypassWindowManagerHint
            x: tabBox.screenGeometry.x + (tabBox.screenGeometry.width - width) / 2
            y: tabBox.screenGeometry.y + (tabBox.screenGeometry.height - height) / 2
            onSceneGraphError: () => {}

            mainItem: FocusScope {
                id: board

                readonly property int most: Math.max(1, Math.floor(tabBox.screenGeometry.width * 0.88 / grid.cellWidth))
                readonly property int columns: {
                    const count = Math.max(1, grid.count);
                    if (count <= Math.min(most, 6)) {
                        return count;
                    }
                    return Math.min(most, Math.max(4, Math.ceil(Math.sqrt(count * 1.8))));
                }

                focus: true
                width: grid.count === 0 ? 320 : columns * grid.cellWidth + 8
                height: grid.count === 0 ? 80
                    : Math.min(tabBox.screenGeometry.height * 0.8, Math.ceil(grid.count / columns) * grid.cellHeight + 8)

                GridView {
                    id: grid
                    anchors.fill: parent
                    anchors.margins: 4
                    focus: true
                    clip: true
                    model: tabBox.model
                    currentIndex: tabBox.currentIndex
                    cellWidth: 246
                    cellHeight: 190
                    keyNavigationWraps: true
                    highlightMoveDuration: 0
                    boundsBehavior: Flickable.StopAtBounds
                    onCurrentIndexChanged: tabBox.currentIndex = currentIndex

                    delegate: Item {
                        id: cell

                        required property int index
                        required property var model
                        readonly property bool chosen: GridView.isCurrentItem

                        width: grid.cellWidth
                        height: grid.cellHeight
                        Accessible.name: model.caption
                        Accessible.role: Accessible.ListItem

                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: 4
                            radius: 12
                            color: cell.chosen ? "#34324f" : hover.hovered ? "#1affffff" : "transparent"
                        }
                        HoverHandler { id: hover }
                        TapHandler { onTapped: tabBox.model.activate(cell.index) }

                        Item {
                            id: shot
                            x: 16
                            y: 16
                            width: parent.width - 32
                            height: 124
                            KWin.WindowThumbnail {
                                anchors.fill: parent
                                wId: cell.model.windowId
                            }
                        }
                        Round {
                            anchors.right: shot.right
                            anchors.top: shot.top
                            anchors.margins: -6
                            size: 28
                            glyph: 16
                            symbol: "close"
                            Accessible.name: "Fechar"
                            visible: (cell.model.closeable ?? false) && typeof tabBox.model.close !== "undefined" && hover.hovered
                            onClicked: tabBox.model.close(cell.index)
                        }
                        Row {
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.top: shot.bottom
                            anchors.topMargin: 12
                            spacing: 8
                            Kirigami.Icon {
                                anchors.verticalCenter: parent.verticalCenter
                                source: cell.model.icon
                                width: 18
                                height: 18
                            }
                            Txt {
                                anchors.verticalCenter: parent.verticalCenter
                                width: Math.min(implicitWidth, cell.width - 62)
                                text: cell.model.caption
                                size: 14
                                font.weight: cell.chosen ? Font.DemiBold : Font.Normal
                                color: cell.chosen ? "#dddcff" : "#f3f3f3"
                            }
                        }
                    }
                }

                Txt {
                    anchors.centerIn: parent
                    visible: grid.count === 0
                    text: "Nenhuma janela aberta"
                    soft: true
                }

                Keys.onPressed: event => {
                    if (event.key === Qt.Key_Left) {
                        grid.moveCurrentIndexLeft();
                    } else if (event.key === Qt.Key_Right) {
                        grid.moveCurrentIndexRight();
                    } else if (event.key === Qt.Key_Up) {
                        grid.moveCurrentIndexUp();
                    } else if (event.key === Qt.Key_Down) {
                        grid.moveCurrentIndexDown();
                    }
                }
            }
        }
    }
}
