import QtQuick
import QtQuick.Templates as T

GridView {
    id: root

    property var page
    property int columns: 2
    property bool tall: false
    property bool chosen: false
    property bool sortable: false

    function step(horizontal, vertical) {
        if (!count) {
            return;
        }
        if (currentIndex < 0) {
            currentIndex = 0;
            return;
        }
        const next = currentIndex + horizontal + vertical * columns;
        currentIndex = Math.max(0, Math.min(count - 1, next));
        positionViewAtIndex(currentIndex, GridView.Contain);
    }
    function run() {
        if (count) {
            page.trigger(model, Math.max(0, currentIndex));
        }
    }

    clip: true
    boundsBehavior: Flickable.StopAtBounds
    keyNavigationEnabled: false
    highlight: null
    cellWidth: Math.floor((width - (Math.ceil(count / columns) * cellHeight > height + 1 ? 12 : 0)) / columns)
    T.ScrollBar.vertical: ScrollMark { id: bar }
    delegate: Item {
        id: cell

        required property var model
        required property int index

        width: root.cellWidth
        height: root.cellHeight
        AppItem {
            model: cell.model
            index: cell.index
            view: root
            page: root.page
            tall: root.tall
            chosen: root.chosen
            width: parent.width - (root.tall ? 0 : 6)
            height: parent.height - (root.tall ? 0 : 6)
        }
    }
    move: Transition { NumberAnimation { properties: "x,y"; duration: 150; easing.type: Easing.OutCubic } }
    moveDisplaced: Transition { NumberAnimation { properties: "x,y"; duration: 150; easing.type: Easing.OutCubic } }

    DropArea {
        anchors.fill: parent
        enabled: root.sortable
        onPositionChanged: drag => {
            const item = root.page.dragged;
            if (!item || item.view !== root) {
                return;
            }
            const target = root.indexAt(drag.x + root.contentX, drag.y + root.contentY);
            if (target >= 0 && target !== item.index) {
                root.model.moveRow(item.index, target);
                root.currentIndex = target;
            }
            drag.accept(Qt.MoveAction);
        }
        onDropped: drag => {
            if (!root.page.dragged && drag.hasUrls) {
                for (const url of drag.urls) {
                    root.model.addFavoriteTo(String(url), ":global");
                }
            }
        }
    }
}
