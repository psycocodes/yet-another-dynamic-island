import QtQuick
import QtQuick.Layouts
import ".."

// "label ........ value" line inside a details card
RowLayout {
    property string label; property string value
    visible: value !== ""
    Layout.fillWidth: true
    Text { text: parent.label; color: Theme.subtext; font.family: Theme.font; font.pixelSize: 11 }
    Item { Layout.fillWidth: true }
    Text { text: parent.value; color: Theme.text; font.family: Theme.font; font.pixelSize: 11; elide: Text.ElideMiddle; Layout.maximumWidth: 180; horizontalAlignment: Text.AlignRight }
}
