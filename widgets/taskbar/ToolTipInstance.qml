/*
    SPDX-FileCopyrightText: 2013 Sebastian Kügler <sebas@kde.org>
    SPDX-FileCopyrightText: 2014 Martin Gräßlin <mgraesslin@kde.org>
    SPDX-FileCopyrightText: 2016 Kai Uwe Broulik <kde@privat.broulik.de>
    SPDX-FileCopyrightText: 2017 Roman Gilg <subdiff@gmail.com>

    SPDX-License-Identifier: LGPL-2.0-or-later
*/

import QtQuick
import QtQuick.Layouts
import Qt5Compat.GraphicalEffects as GE

import org.kde.plasma.plasmoid
import org.kde.plasma.components as PlasmaComponents3
import org.kde.plasma.private.mpris as Mpris
import org.kde.kirigami as Kirigami

Item {
    id: root

    required property var model
    required property int index
    required property var submodelIndex
    required property int appPid
    required property string display
    required property bool isMinimized
    required property bool isOnAllVirtualDesktops
    required property var virtualDesktops
    required property list<string> activities
    required property bool isReadyForPainting

    property bool hasTrackInATitle: false
    property int orientation: ListView.Vertical

    readonly property bool previews: Plasmoid.configuration.showToolTips && toolTipDelegate.isWin
    readonly property int inset: toolTipDelegate.isWin ? 8 : 4
    readonly property bool current: toolTipDelegate.isGroup && (toolTipDelegate.parentTask?.model.IsActive ?? false) && index === tasksModel.activeTask.row
    readonly property bool pointed: (area.item as MouseArea)?.containsMouse || closeButton.hovered
    readonly property var winId: toolTipDelegate.isWin ? toolTipDelegate.windows[index] : undefined
    readonly property var player: toolTipDelegate.playerData
    readonly property bool titleIncludesTrack: player !== null && title.includes(player.track)
    readonly property bool holdsMedia: (hasTrackInATitle && titleIncludesTrack) || (!hasTrackInATitle && index === 0)

    readonly property string title: {
        if (!toolTipDelegate.isWin) {
            return toolTipDelegate.appName;
        }
        if (!display.match(/\s+(—|-|–)/)) {
            return display || toolTipDelegate.appName;
        }
        const text = `${(display.match(/.*(?=\s+(—|-|–))/) || [""])[0]}${(display.match(/<\d+>/) || [""]).pop()}`;
        return text || toolTipDelegate.appName;
    }

    ListView.onPooled: width = height = 0
    ListView.onReused: width = height = undefined

    implicitWidth: toolTipDelegate.isWin ? toolTipDelegate.tooltipInstanceMaximumWidth
                                         : Math.min(280, Math.ceil(Math.max(name.implicitWidth, subtext.implicitWidth)) + 2 + inset * 2)
    implicitHeight: column.implicitHeight + inset * 2

    Rectangle {
        anchors.fill: parent
        radius: 16
        visible: toolTipDelegate.isWin
        color: root.pointed ? "#34324f" : root.current ? "#242338" : "transparent"
    }

    Loader {
        id: area
        anchors.fill: parent
        active: root.index !== -1 && toolTipDelegate.isWin
        sourceComponent: ToolTipWindowMouseArea {
            rootTask: toolTipDelegate.parentTask
            modelIndex: root.submodelIndex
            winId: root.winId
        }
    }

    ColumnLayout {
        id: column
        x: root.inset
        y: root.inset
        width: parent.width - root.inset * 2
        spacing: 6

        RowLayout {
            Layout.fillWidth: true
            Layout.leftMargin: toolTipDelegate.isWin ? 4 : 0
            spacing: 4

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0

                Text {
                    id: name
                    Layout.fillWidth: true
                    text: root.title
                    textFormat: Text.PlainText
                    color: "#f3f3f3"
                    font.family: Kirigami.Theme.defaultFont.family
                    font.pixelSize: 13
                    font.weight: Font.Medium
                    elide: Text.ElideRight
                    maximumLineCount: 1
                }

                Text {
                    id: subtext
                    Layout.fillWidth: true
                    text: {
                        const value = toolTipDelegate.isWin ? root.generateSubText() : toolTipDelegate.genericName;
                        return value === root.title ? "" : value;
                    }
                    visible: text.length > 0
                    textFormat: Text.PlainText
                    color: "#b9b9b9"
                    font.family: Kirigami.Theme.defaultFont.family
                    font.pixelSize: 12
                    elide: Text.ElideRight
                }
            }

            Kirigami.Badge {
                visible: root.index === 0 && toolTipDelegate.smartLauncherCountVisible
                text: toolTipDelegate.smartLauncherCount
            }

            PlasmaComponents3.ToolButton {
                id: closeButton
                visible: toolTipDelegate.isWin
                Layout.preferredWidth: 24
                Layout.preferredHeight: 24
                icon.name: "window-close"
                icon.width: 16
                icon.height: 16
                display: PlasmaComponents3.AbstractButton.IconOnly
                text: i18nc("@info:tooltip Close this window", "Close window")
                onClicked: {
                    tasks.cancelHighlightWindows();
                    tasksModel.requestClose(root.submodelIndex);
                }
            }
        }

        Item {
            id: thumbnailSourceItem

            readonly property var winId: root.winId
            readonly property bool cover: art.status === Image.Ready && root.titleIncludesTrack

            Layout.fillWidth: true
            Layout.preferredHeight: Math.round(width * 9 / 16)
            visible: root.previews

            Rectangle {
                anchors.fill: parent
                radius: 10
                color: "#000000"
                opacity: 0.45
            }

            Item {
                anchors.fill: parent
                layer.enabled: true
                layer.effect: GE.OpacityMask {
                    maskSource: Rectangle {
                        width: thumbnailSourceItem.width
                        height: thumbnailSourceItem.height
                        radius: 10
                    }
                }

                Loader {
                    id: pipeWireLoader
                    anchors.fill: parent
                    active: root.previews && !toolTipDelegate.isLauncher && !thumbnailSourceItem.cover
                        && toolTipDelegate.isReadyForPainting && root.index !== -1
                    source: "PipeWireThumbnail.qml"
                }

                Image {
                    id: art
                    anchors.fill: parent
                    source: toolTipDelegate.playerData?.artUrl ?? ""
                    sourceSize: Qt.size(width * 2, height * 2)
                    fillMode: Image.PreserveAspectCrop
                    retainWhileLoading: true
                    visible: thumbnailSourceItem.cover
                }
            }

            Kirigami.Icon {
                anchors.centerIn: parent
                width: 32
                height: 32
                source: toolTipDelegate.icon
                visible: !thumbnailSourceItem.cover && !((pipeWireLoader.item as PipeWireThumbnail)?.hasThumbnail ?? false)
            }
        }

        Loader {
            Layout.fillWidth: true
            Layout.leftMargin: 4
            visible: active
            active: ((toolTipDelegate.parentTask?.tooltipControlsEnabled ?? false) && root.player && root.holdsMedia) ?? false
            sourceComponent: RowLayout {
                id: media

                readonly property bool playing: root.player?.playbackStatus === Mpris.PlaybackStatus.Playing

                enabled: root.player?.canControl ?? false
                spacing: 0

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0

                    Text {
                        Layout.fillWidth: true
                        text: root.titleIncludesTrack ? (root.player?.artist || root.player?.track || "") : (root.player?.track ?? "")
                        textFormat: Text.PlainText
                        color: "#dcdcdc"
                        font.family: Kirigami.Theme.defaultFont.family
                        font.pixelSize: 12
                        elide: Text.ElideRight
                    }

                    Text {
                        Layout.fillWidth: true
                        text: root.titleIncludesTrack ? "" : (root.player?.artist ?? "")
                        visible: text.length > 0
                        textFormat: Text.PlainText
                        color: "#b9b9b9"
                        font.family: Kirigami.Theme.defaultFont.family
                        font.pixelSize: 11
                        elide: Text.ElideRight
                    }
                }

                PlasmaComponents3.ToolButton {
                    Layout.preferredWidth: 28
                    Layout.preferredHeight: 28
                    icon.width: 18
                    icon.height: 18
                    icon.name: "media-skip-backward"
                    enabled: root.player?.canGoPrevious ?? false
                    onClicked: root.player.Previous()
                }

                PlasmaComponents3.ToolButton {
                    Layout.preferredWidth: 28
                    Layout.preferredHeight: 28
                    icon.width: 18
                    icon.height: 18
                    icon.name: media.playing ? "media-playback-pause" : "media-playback-start"
                    enabled: (media.playing ? root.player?.canPause : root.player?.canPlay) ?? false
                    onClicked: media.playing ? root.player.Pause() : root.player.Play()
                }

                PlasmaComponents3.ToolButton {
                    Layout.preferredWidth: 28
                    Layout.preferredHeight: 28
                    icon.width: 18
                    icon.height: 18
                    icon.name: "media-skip-forward"
                    enabled: root.player?.canGoNext ?? false
                    onClicked: root.player.Next()
                }
            }
        }

        Loader {
            Layout.fillWidth: true
            visible: active
            active: toolTipDelegate.parentTask !== null && pulseAudio.item !== null
                && toolTipDelegate.parentTask.tooltipControlsEnabled && toolTipDelegate.parentTask.hasAudioStream && root.holdsMedia
            sourceComponent: RowLayout {
                spacing: 4

                PlasmaComponents3.ToolButton {
                    Layout.preferredWidth: 28
                    Layout.preferredHeight: 28
                    icon.width: 16
                    icon.height: 16
                    icon.name: checked ? "audio-volume-muted" : slider.percent <= 25 ? "audio-volume-low" : slider.percent <= 75 ? "audio-volume-medium" : "audio-volume-high"
                    checked: toolTipDelegate.parentTask.muted
                    onClicked: toolTipDelegate.parentTask.toggleMuted()
                }

                PlasmaComponents3.Slider {
                    id: slider

                    readonly property int percent: Math.round(value / to * 100)
                    readonly property int loudest: toolTipDelegate.parentTask.audioStreams.reduce((most, stream) => Math.max(most, stream.volume), 0)

                    Layout.fillWidth: true
                    from: pulseAudio.item.minimalVolume
                    to: pulseAudio.item.normalVolume
                    value: loudest
                    stepSize: to / 100
                    opacity: toolTipDelegate.parentTask.muted ? 0.5 : 1
                    onMoved: toolTipDelegate.parentTask.audioStreams.forEach(stream => {
                        let volume = Math.max(from, value);
                        if (volume > 0 && loudest > 0) {
                            volume = Math.min(Math.round(stream.volume / loudest * volume), to);
                        }
                        stream.model.Volume = volume;
                        stream.model.Muted = volume === 0;
                    })
                }

                Text {
                    Layout.preferredWidth: 34
                    horizontalAlignment: Text.AlignRight
                    text: `${slider.percent}%`
                    color: "#b9b9b9"
                    font.family: Kirigami.Theme.defaultFont.family
                    font.pixelSize: 12
                }
            }
        }
    }

    function generateSubText(): string {
        const subTextEntries = [];

        if (!Plasmoid.configuration.showOnlyCurrentDesktop && virtualDesktopInfo.numberOfDesktops > 1) {
            if (!isOnAllVirtualDesktops && virtualDesktops.length > 0) {
                const virtualDesktopNameList = virtualDesktops.map(virtualDesktop => {
                    const index = virtualDesktopInfo.desktopIds.indexOf(virtualDesktop);
                    return virtualDesktopInfo.desktopNames[index];
                });

                subTextEntries.push(i18nc("Comma-separated list of desktops", "On %1",
                    virtualDesktopNameList.join(", ")));
            } else if (isOnAllVirtualDesktops) {
                subTextEntries.push(i18nc("Comma-separated list of desktops", "Pinned to all desktops"));
            }
        }

        if (activities.length === 0 && activityInfo.numberOfRunningActivities > 1) {
            subTextEntries.push(i18nc("Which virtual desktop a window is currently on",
                "Available on all activities"));
        } else if (activities.length > 0) {
            const activityNames = activities
                .filter(activity => activity !== activityInfo.currentActivity)
                .map(activity => activityInfo.activityName(activity))
                .filter(activityName => activityName !== "");

            if (Plasmoid.configuration.showOnlyCurrentActivity) {
                if (activityNames.length > 0) {
                    subTextEntries.push(i18nc("Activities a window is currently on (apart from the current one)",
                        "Also available on %1", activityNames.join(", ")));
                }
            } else if (activityNames.length > 0) {
                subTextEntries.push(i18nc("Which activities a window is currently on",
                    "Available on %1", activityNames.join(", ")));
            }
        }

        return subTextEntries.join("\n");
    }
}
