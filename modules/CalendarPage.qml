import QtQuick
import QtQuick.Layouts
import Quickshell
import ".."

// Calendar tab, styled after macOS Calendar: Schedule / Week / Month views.
// Month: grid (today in red, dots on busy days), click a day to list its events.
// Week: 7-day time grid with event blocks and a now-line. Schedule: next two weeks as a list.
ColumnLayout {
    id: root
    signal back()
    signal openApp()
    spacing: 8

    readonly property color red: "#e06c66" // softened macOS red
    SystemClock { id: clock; precision: SystemClock.Minutes }
    readonly property string todayIso: Qt.formatDate(clock.date, "yyyy-MM-dd")
    readonly property int firstDow: Qt.locale().firstDayOfWeek % 7 // 0 = Sunday

    function parse(s) { const p = s.split("-"); return new Date(+p[0], +p[1] - 1, +p[2]) }
    function iso(d) { return Qt.formatDate(d, "yyyy-MM-dd") }
    function addDays(d, n) { return new Date(d.getFullYear(), d.getMonth(), d.getDate() + n) }
    function dayLabel(s) {
        const off = Math.round((parse(s) - parse(todayIso)) / 86400000)
        return off === 0 ? "Today" : off === 1 ? "Tomorrow" : Qt.formatDate(parse(s), "ddd d MMM")
    }

    // month view state
    readonly property date first: parse(Cal.month + "-01")
    readonly property int lead: (first.getDay() - firstDow + 7) % 7
    readonly property int daysIn: new Date(first.getFullYear(), first.getMonth() + 1, 0).getDate()
    // week view state
    readonly property date weekStart: { const d = parse(Cal.selected); return addDays(d, -((d.getDay() - firstDow + 7) % 7)) }

    function prev() {
        if (Cal.view === "week") Cal.selected = iso(addDays(parse(Cal.selected), -7))
        else Cal.month = Qt.formatDate(new Date(first.getFullYear(), first.getMonth() - 1, 1), "yyyy-MM")
    }
    function next() {
        if (Cal.view === "week") Cal.selected = iso(addDays(parse(Cal.selected), 7))
        else Cal.month = Qt.formatDate(new Date(first.getFullYear(), first.getMonth() + 1, 1), "yyyy-MM")
    }
    function goToday() { Cal.selected = todayIso; Cal.month = todayIso.slice(0, 7); schedScroll.contentY = 0 }
    onVisibleChanged: if (visible) goToday()

    PageHeader {
        Layout.fillWidth: true
        title: "Calendar"
        showPower: false
        busy: Cal.loading
        onBack: root.back()
        onRefresh: Cal.load()
        onOpenApp: root.openApp()
        PageHeader.IconBtn { icon: "󰐕"; onHit: Cal.addFromClipboard() } // add the iCal link on the clipboard
    }

    // ---- view switcher ----
    Rectangle {
        id: seg
        Layout.fillWidth: true
        implicitHeight: 28; radius: 9
        color: Theme.pill
        readonly property var views: ["schedule", "week", "month"]
        Rectangle { // sliding highlight
            width: seg.width / 3 - 4; height: seg.height - 4; radius: 7
            y: 2; x: 2 + Math.max(0, seg.views.indexOf(Cal.view)) * seg.width / 3
            color: Theme.pillHover
            Behavior on x { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
        }
        Row {
            anchors.fill: parent
            Repeater {
                model: ["Schedule", "Week", "Month"]
                Item {
                    id: segItem
                    required property string modelData
                    width: seg.width / 3; height: seg.height
                    Text { anchors.centerIn: parent; text: segItem.modelData
                        color: Cal.view === segItem.modelData.toLowerCase() ? Theme.text : Theme.subtext
                        font.family: Theme.font; font.pixelSize: 11; font.weight: Font.DemiBold }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Cal.view = segItem.modelData.toLowerCase() }
                }
            }
        }
    }

    // ---- shared bits ----
    component NavBtn: IconButton { signal hit(); onClicked: hit(); size: 26; iconSize: 12; base: Theme.pillHover }
    component NavRow: RowLayout {
        id: nr
        property string label
        property string sub
        Layout.fillWidth: true; spacing: 2
        Text { text: nr.label; color: root.red; font.family: Theme.font; font.pixelSize: 13; font.weight: Font.Bold; Layout.leftMargin: 6
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.goToday() } } // tap the title = today
        Text { text: nr.sub; color: Theme.subtext; font.family: Theme.font; font.pixelSize: 13; Layout.fillWidth: true; Layout.leftMargin: 4 }
        NavBtn { icon: "󰅁"; onHit: root.prev() }
        NavBtn { icon: "󰅂"; onHit: root.next() }
    }
    component EventRow: RowLayout { // ● Title ........ 09:00 [– 10:00]
        id: er
        property var ev
        property bool showEnd: false
        Layout.fillWidth: true; implicitHeight: 24; spacing: 8
        Rectangle { implicitWidth: 7; implicitHeight: 7; radius: 3.5; color: Cal.colorOf(er.ev.cal) }
        Text { Layout.fillWidth: true; elide: Text.ElideRight; textFormat: Text.PlainText; text: er.ev.title
            color: Theme.text; font.family: Theme.font; font.pixelSize: 12 }
        Text { text: er.ev.allDay ? "All-day" : (er.showEnd && er.ev.end ? er.ev.start + " – " + er.ev.end : er.ev.start)
            color: Theme.subtext; font.family: Theme.font; font.pixelSize: 11
            font.features: ({ "tnum": 1 }) }
    }
    component Card: Rectangle {
        default property alias content: inner.data
        Layout.fillWidth: true
        implicitHeight: inner.implicitHeight + 24; radius: 20
        color: Theme.pill
        ColumnLayout { id: inner; anchors { left: parent.left; right: parent.right; top: parent.top; margins: 12 } spacing: 6 }
    }

    Text { // empty state: how to add calendars
        visible: Cal.calendars === 0
        Layout.fillWidth: true; Layout.leftMargin: 6; Layout.rightMargin: 6; wrapMode: Text.Wrap
        text: "Add your calendars: in Google Calendar open Settings → a calendar → Integrate calendar, copy its <b>Secret address in iCal format</b>, then press <b>+</b> above. Repeat for each calendar."
        color: Theme.subtext; font.family: Theme.font; font.pixelSize: 11; lineHeight: 1.2
    }

    // ---- schedule: next 15 days grouped by day ----
    Card {
        id: schedule
        visible: Cal.view === "schedule"
        readonly property var dayGroups: {
            const out = []
            const start = root.parse(root.todayIso)
            for (let i = 0; i < 15; i++) {
                const k = root.iso(root.addDays(start, i))
                const evs = Cal.days[k] ?? []
                if (evs.length > 0) out.push({ iso: k, evs: evs, isToday: k === root.todayIso })
            }
            return out
        }
        RowLayout {
            Layout.fillWidth: true; spacing: 6
            Text { text: "UPCOMING"; color: root.red; font.family: Theme.font; font.pixelSize: 13; font.weight: Font.Bold; Layout.leftMargin: 4
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.goToday() } }
            Text {
                text: Qt.formatDate(clock.date, "d MMM").toUpperCase() + " – " + Qt.formatDate(root.addDays(clock.date, 14), "d MMM").toUpperCase()
                color: Theme.subtext; font.family: Theme.font; font.pixelSize: 12; Layout.fillWidth: true
            }
        }
        Text {
            visible: schedule.dayGroups.length === 0
            text: Cal.error || "Nothing in the next 15 days"; Layout.leftMargin: 4
            color: Theme.subtext; font.family: Theme.font; font.pixelSize: 11
        }
        Flickable {
            id: schedScroll
            visible: schedule.dayGroups.length > 0
            Layout.fillWidth: true
            implicitHeight: Math.min(340, schedCol.implicitHeight)
            contentWidth: width; contentHeight: schedCol.implicitHeight
            clip: true; boundsBehavior: Flickable.StopAtBounds
            Behavior on contentY { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
            WheelHandler {
                orientation: Qt.Vertical
                acceptedDevices: PointerDevice.AllDevices
                onWheel: e => {
                    const maxY = Math.max(0, schedScroll.contentHeight - schedScroll.height)
                    const d = e.pixelDelta.y !== 0 ? e.pixelDelta.y : e.angleDelta.y * 0.6
                    schedScroll.contentY = Math.max(0, Math.min(maxY, schedScroll.contentY - d))
                }
            }
            ColumnLayout {
                id: schedCol
                width: schedScroll.width; spacing: 8
                Repeater {
                    model: schedule.dayGroups
                    ColumnLayout {
                        id: dg
                        required property var modelData
                        required property int index
                        Layout.fillWidth: true; spacing: 6
                        Rectangle { visible: dg.index > 0; Layout.fillWidth: true; implicitHeight: 1; color: Qt.rgba(1, 1, 1, 0.06) }
                        RowLayout {
                            Layout.fillWidth: true; spacing: 10
                            Text {
                                Layout.preferredWidth: 88; Layout.alignment: Qt.AlignTop; Layout.topMargin: 4; Layout.leftMargin: 4
                                text: root.dayLabel(dg.modelData.iso)
                                color: dg.modelData.isToday ? root.red : Theme.text
                                font.family: Theme.font; font.pixelSize: 11; font.weight: Font.DemiBold
                            }
                            ColumnLayout {
                                Layout.fillWidth: true; spacing: 1
                                Repeater {
                                    model: dg.modelData.evs
                                    EventRow { required property var modelData; ev: modelData; showEnd: true }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // ---- month: grid on the left, the selected day on the right (wide, not long) ----
    RowLayout {
        visible: Cal.view === "month"
        Layout.fillWidth: true; spacing: Theme.gap
    Card {
        id: monthCard
        Layout.fillWidth: false; Layout.preferredWidth: 290; Layout.alignment: Qt.AlignTop
        NavRow { label: Qt.formatDate(root.first, "MMM").toUpperCase(); sub: Qt.formatDate(root.first, "yyyy") }
        Grid {
            id: grid
            Layout.fillWidth: true
            columns: 7
            readonly property real cw: width / 7
            Repeater {
                model: 7
                Text {
                    required property int index
                    width: grid.cw; height: 20; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                    text: Qt.locale().dayName((root.firstDow + index) % 7, Locale.NarrowFormat)
                    color: Theme.subtext; font.family: Theme.font; font.pixelSize: 10; font.weight: Font.DemiBold
                }
            }
            Repeater {
                model: Math.ceil((root.lead + root.daysIn) / 7) * 7
                Item {
                    id: cell
                    required property int index
                    readonly property int day: index - root.lead + 1
                    readonly property bool inMonth: day >= 1 && day <= root.daysIn
                    readonly property string iso: Cal.month + "-" + (day < 10 ? "0" : "") + day
                    readonly property bool isToday: inMonth && iso === root.todayIso
                    readonly property bool isSel: inMonth && iso === Cal.selected && !isToday
                    readonly property int dow: (root.firstDow + index) % 7
                    width: grid.cw; height: 28
                    Rectangle {
                        id: disc
                        anchors { horizontalCenter: parent.horizontalCenter; top: parent.top; topMargin: 2 }
                        width: 22; height: 22; radius: 11
                        color: cell.isToday ? root.red : "transparent"
                        border.width: cell.isSel ? 1.5 : 0; border.color: Theme.subtext
                    }
                    Text {
                        anchors.centerIn: disc
                        visible: cell.inMonth
                        text: cell.day
                        color: cell.isToday ? "#ffffff" : (cell.dow === 0 || cell.dow === 6) ? Theme.subtext : Theme.text
                        font.family: Theme.font; font.pixelSize: 11; font.weight: cell.isToday ? Font.Bold : Font.Medium
                    }
                    Row { // one dot per calendar with events that day (max 3), in its colour
                        visible: cell.inMonth
                        spacing: 2
                        anchors { horizontalCenter: parent.horizontalCenter; top: disc.bottom; topMargin: 1 }
                        Repeater {
                            model: [...new Set((Cal.days[cell.iso] ?? []).map(e => e.cal))].slice(0, 3)
                            Rectangle { required property int modelData; width: 4; height: 4; radius: 2; color: Cal.colorOf(modelData) }
                        }
                    }
                    MouseArea { anchors.fill: parent; enabled: cell.inMonth; cursorShape: Qt.PointingHandCursor; onClicked: Cal.selected = cell.iso }
                }
            }
        }
    }
    Card { // events of the selected day
        id: dayCard
        Layout.fillHeight: true; Layout.alignment: Qt.AlignTop
        readonly property var list: Cal.days[Cal.selected] ?? []
        Text { text: root.dayLabel(Cal.selected); color: Theme.text; font.family: Theme.font; font.pixelSize: 12; font.weight: Font.Bold; Layout.leftMargin: 4 }
        Text { visible: dayCard.list.length === 0; text: Cal.error || "No events"; Layout.leftMargin: 4
            color: Theme.subtext; font.family: Theme.font; font.pixelSize: 11 }
        Repeater { model: dayCard.list.slice(0, 9); EventRow { required property var modelData; ev: modelData; Layout.leftMargin: 4 } }
        Text { visible: dayCard.list.length > 9; text: (dayCard.list.length - 9) + " more"; Layout.leftMargin: 15
            color: Theme.subtext; font.family: Theme.font; font.pixelSize: 10 }
    }

    }

    // ---- week: one full-width row per day, events as chips you can scroll sideways ----
    Card {
        id: week
        visible: Cal.view === "week"
        readonly property var dates: [0, 1, 2, 3, 4, 5, 6].map(i => root.iso(root.addDays(root.weekStart, i)))
        NavRow {
            label: Qt.formatDate(root.weekStart, "d") + " – " + Qt.formatDate(root.addDays(root.weekStart, 6), "d MMM").toUpperCase()
            sub: Qt.formatDate(root.addDays(root.weekStart, 6), "yyyy")
        }
        Repeater {
            model: week.dates
            RowLayout {
                id: day
                required property string modelData
                required property int index
                readonly property var evs: Cal.days[modelData] ?? []
                readonly property bool isToday: modelData === root.todayIso
                Layout.fillWidth: true; spacing: 8
                Column { // date stamp
                    Layout.preferredWidth: 28
                    Text { anchors.horizontalCenter: parent.horizontalCenter
                        text: Qt.locale().dayName(root.parse(day.modelData).getDay(), Locale.ShortFormat).toUpperCase()
                        color: day.isToday ? root.red : Theme.subtext; font.family: Theme.font; font.pixelSize: 9; font.weight: Font.DemiBold }
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 22; height: 22; radius: 11; color: day.isToday ? root.red : "transparent"
                        Text { anchors.fill: parent; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                            text: root.parse(day.modelData).getDate(); color: day.isToday ? "#ffffff" : Theme.text
                            font.family: Theme.font; font.pixelSize: 12; font.weight: Font.DemiBold }
                    }
                }
                Flow { // chips wrap onto extra lines, so the day row grows to fit every event
                    id: chips
                    Layout.fillWidth: true; Layout.alignment: Qt.AlignVCenter
                    Layout.preferredHeight: Math.max(30, childrenRect.height)
                    spacing: 6
                    Text { visible: day.evs.length === 0; text: "No events"; color: Qt.alpha(Theme.subtext, 0.6)
                        font.family: Theme.font; font.pixelSize: 11; height: 30; verticalAlignment: Text.AlignVCenter }
                        Repeater {
                            model: day.evs
                            Rectangle { // tinted chip: time over title, in the calendar's colour
                                id: chip
                                required property var modelData
                                readonly property color c: Cal.colorOf(modelData.cal)
                                width: Math.min(chips.width, Math.max(t1.implicitWidth, t2.implicitWidth) + 18); height: 30; radius: 8
                                color: Qt.alpha(c, 0.2)
                                Rectangle { x: 3; y: 4; width: 2; height: parent.height - 8; radius: 1; color: chip.c }
                                Column {
                                    anchors { left: parent.left; leftMargin: 10; right: parent.right; rightMargin: 6; verticalCenter: parent.verticalCenter }
                                    Text { id: t1; width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText; text: chip.modelData.title
                                        color: Qt.lighter(chip.c, 1.45); font.family: Theme.font; font.pixelSize: 11; font.weight: Font.DemiBold }
                                    Text { id: t2; text: chip.modelData.allDay ? "All-day" : chip.modelData.start + " – " + chip.modelData.end
                                        color: Qt.alpha(Qt.lighter(chip.c, 1.45), 0.75); font.family: Theme.font; font.pixelSize: 9 }
                                }
                            }
                        }
                }
            }
        }
    }

    Flow { // calendars: tap a name to show/hide it, tap its dot to change colour
        visible: Cal.cals.length > 0
        Layout.fillWidth: true; Layout.leftMargin: 6; Layout.rightMargin: 6; spacing: 10
        Repeater {
            model: Cal.cals
            Row {
                id: lg
                required property var modelData
                required property int index
                spacing: 5
                opacity: lg.modelData.hidden ? 0.4 : 1
                Rectangle {
                    width: 10; height: 10; radius: 5; anchors.verticalCenter: parent.verticalCenter
                    color: lg.modelData.hidden ? "transparent" : lg.modelData.color
                    border.width: lg.modelData.hidden ? 1.5 : 0; border.color: lg.modelData.color
                    MouseArea { anchors.fill: parent; anchors.margins: -5; cursorShape: Qt.PointingHandCursor; onClicked: Cal.cycleColor(lg.index) }
                }
                Text { text: lg.modelData.name.length > 28 ? lg.modelData.name.slice(0, 27) + "…" : lg.modelData.name
                    textFormat: Text.PlainText; color: Theme.subtext; font.family: Theme.font; font.pixelSize: 11
                    font.strikeout: lg.modelData.hidden
                    MouseArea { anchors.fill: parent; anchors.margins: -4; cursorShape: Qt.PointingHandCursor; onClicked: Cal.toggleCal(lg.index) } }
            }
        }
    }

}
