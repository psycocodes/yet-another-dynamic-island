import QtQuick
import QtQuick.Layouts
import ".."

// Today (max 3) from the Obsidian daily note: check off, add, delete, or push to Later.md.
Rectangle {
    id: root
    implicitHeight: col.implicitHeight + 2 * Theme.pad
    radius: Theme.rCard
    color: Theme.pill
    property bool adding: false
    onVisibleChanged: if (!visible) adding = false

    component Mini: IconButton { signal hit(); onClicked: hit(); size: 24; iconSize: 12; base: Theme.pillHover }

    ColumnLayout {
        id: col
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: Theme.pad }
        spacing: 4

        RowLayout {
            Layout.fillWidth: true
            Text { text: "Today"; color: Theme.text; font.family: Theme.font; font.pixelSize: 13; font.weight: Font.DemiBold }
            Text {
                Layout.fillWidth: true
                text: Tasks.dayEnded ? "  Day's ending, write today down" : Tasks.tasks.length ? "  " + Tasks.doneCount + "/" + Tasks.tasks.length + " done" : ""
                color: Tasks.dayEnded ? Theme.accent : Theme.subtext; font.family: Theme.font; font.pixelSize: 11
                elide: Text.ElideRight
            }
            Mini { icon: "󰐕"; visible: Tasks.tasks.length < Tasks.max && !root.adding; onHit: { root.adding = true; field.forceActiveFocus() } }
        }

        Repeater {
            model: Tasks.tasks
            Item {
                id: row
                required property var modelData
                required property int index
                Layout.fillWidth: true
                implicitHeight: 26
                HoverHandler { id: hov }
                Text { font.family: Theme.iconFont; // check circle
                    id: box
                    anchors.verticalCenter: parent.verticalCenter
                    text: row.modelData.done ? "󰗠" : "󰄰"
                    font.pixelSize: 15; color: row.modelData.done ? Theme.text : Theme.subtext
                    MouseArea { anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor; onClicked: Tasks.toggle(row.index) }
                }
                Text {
                    anchors { left: box.right; leftMargin: 8; right: acts.left; rightMargin: 4; verticalCenter: parent.verticalCenter }
                    textFormat: Text.PlainText; elide: Text.ElideRight
                    text: row.modelData.text
                    font.family: Theme.font; font.pixelSize: 12; font.strikeout: row.modelData.done
                    color: row.modelData.done ? Theme.subtext : Theme.text
                }
                Row {
                    id: acts
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    opacity: hov.hovered ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: 120 } }
                    Mini { icon: "󰅐"; onHit: Tasks.later(row.index) }  // move to Later.md
                    Mini { icon: "󰆴"; onHit: Tasks.remove(row.index) }
                }
            }
        }

        Text {
            visible: Tasks.tasks.length === 0 && !root.adding
            text: "Nothing planned. Up to " + Tasks.max + " things."
            color: Theme.subtext; font.family: Theme.font; font.pixelSize: 11
            Layout.topMargin: 2; Layout.bottomMargin: 2
        }

        Rectangle { // new-task field
            visible: root.adding
            Layout.fillWidth: true
            implicitHeight: Theme.row; radius: Theme.rCtl
            color: Theme.pillHover
            border.width: field.activeFocus ? 1 : 0; border.color: Qt.alpha(Theme.text, 0.25)
            TextInput {
                id: field
                anchors { fill: parent; leftMargin: Theme.pad; rightMargin: Theme.pad }
                verticalAlignment: TextInput.AlignVCenter
                color: Theme.text; font.family: Theme.font; font.pixelSize: 12
                selectionColor: Theme.fill; selectedTextColor: Theme.fillText
                clip: true; maximumLength: 120
                Text { anchors.verticalCenter: parent.verticalCenter; visible: !field.text; text: "New task, Enter to add"
                    color: Theme.subtext; font: field.font }
                Keys.onReturnPressed: { if (text.trim()) Tasks.add(text); text = ""; root.adding = false }
                Keys.onEnterPressed: { if (text.trim()) Tasks.add(text); text = ""; root.adding = false }
                Keys.onEscapePressed: e => { text = ""; root.adding = false; e.accepted = true }
            }
        }
        Text { visible: Tasks.error !== ""; text: Tasks.error; color: Theme.accent; font.family: Theme.font; font.pixelSize: 10 }
    }
}
