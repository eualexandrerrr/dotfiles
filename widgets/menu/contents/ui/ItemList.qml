import QtQuick
import QtQuick.Templates as T
import "common"

ListView {
    id: root

    property var page
    property bool chosen: false
    property string heading

    function step(horizontal, vertical) {
        if (!count) {
            return;
        }
        currentIndex = Math.max(0, Math.min(count - 1, currentIndex + vertical));
        positionViewAtIndex(currentIndex, ListView.Contain);
    }
    function run() {
        if (count) {
            page.trigger(model, Math.max(0, currentIndex));
        }
    }

    clip: true
    spacing: 3
    boundsBehavior: Flickable.StopAtBounds
    keyNavigationEnabled: false
    section.property: heading ? "" : "group"
    section.delegate: Txt {
        required property string section
        width: root.width
        height: section ? 34 : 0
        leftPadding: 8
        text: section
        size: 13
        soft: true
        font.weight: Font.Medium
    }
    header: Txt {
        width: root.width
        height: root.heading ? 34 : 0
        leftPadding: 8
        text: root.heading
        size: 13
        soft: true
        font.weight: Font.Medium
    }
    T.ScrollBar.vertical: ScrollMark { id: bar }
    delegate: AppItem {
        width: root.width - (bar.visible ? 12 : 0)
        height: 50
        view: root
        page: root.page
        chosen: root.chosen
        first: root.heading ? index === 0 : ListView.previousSection !== ListView.section
        last: root.heading ? index === root.count - 1 : ListView.nextSection !== ListView.section
    }
}
