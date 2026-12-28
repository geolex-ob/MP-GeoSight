import QtQuick 2.15
import QtQuick.Controls 2.15
import QtQuick.Layouts 1.15
import QtQml.Models 2.15
import Qt.labs.settings 1.1
import GeoSight 1.0

ApplicationWindow {

    Connections {
        // comments live refresh
        target: chartManager
        function onCommentsChanged(col) { root.colRev = root.colRev + 1 }
        function onTraceEdited(sensorId, title, mn, mx) {
            if (!root.csvSyncBusy) sensorCatalog.syncSensor(sensorId, title, mn, mx)
        }
        function onConfigChanged() { root.colRev = root.colRev + 1 }
    }
    id: root
    readonly property var win: root
    property var dbRows: []
    property var dbChoice: []
    function importDb() {
        try {
            console.log("importDb: hasSensorsDb =", sensorCatalog.hasSensorsDb())
            if (!sensorCatalog.hasSensorsDb()) { dbNotFoundDialog.open(); return }
            var db = sensorCatalog.readSensorsDb()
        console.log("importDb: db.length =", db.length)
            if (!db.length) { win.toast("Sensors.DB пуст или не распознан"); return }
            dbRows = db
            var cur = sensorCatalog.csvSensors()
        console.log("importDb: cur.length =", cur.length)
            if (!cur.length) { var ok0 = sensorCatalog.saveCsv(db); console.log("importDb: saveCsv(full) =", ok0);
            win.toast(ok0 ? "Импортировано " + db.length + " параметров" : "Не удалось записать Sensors.csv"); return }
            var ids = {}; for (var i = 0; i < cur.length; ++i) ids[cur[i].id] = true
            var ch = []; for (var j = 0; j < db.length; ++j) ch.push(ids[db[j].id] ? 2 : 1)
            dbChoice = ch
            dbReplaceConfirm.open()
        } catch (e) {
            win.toast("Ошибка импорта: " + e)
            console.log("importDb error:", e)
        }
    }
    function setDbChoice(i, v) { var a = dbChoice.slice(); a[i] = v; dbChoice = a }
    function setAllDbChoice(v) { var a = []; for (var i = 0; i < dbRows.length; ++i) a.push(v); dbChoice = a }
    function dbChoiceCount(v) { var n = 0; for (var i = 0; i < dbChoice.length; ++i) if (dbChoice[i] === v) ++n; return n }
    function applyDbSelection() {
        var cur = sensorCatalog.csvSensors(); var rows = []
        for (var i = 0; i < cur.length; ++i) {
            var s = cur[i]
            rows.push({ id: s.id, name: s.name, unit: s.unit || "", mn: sensorCatalog.displayMin(s.id), mx: sensorCatalog.displayMax(s.id) })
        }
        var byId = {}; for (var k = 0; k < rows.length; ++k) byId[rows[k].id] = rows[k]
        for (var j = 0; j < dbRows.length; ++j) {
            var d = dbRows[j]; var ch = dbChoice[j]
            if (ch === 0) continue
            if (ch === 2 && byId[d.id]) { var r = byId[d.id]; r.name = d.name; r.unit = d.unit; r.mn = d.mn; r.mx = d.mx }
            else if (!byId[d.id]) { rows.push(d); byId[d.id] = d }
        }
        var okA = sensorCatalog.saveCsv(rows)
    console.log("applyDbSelection: saveCsv =", okA, "rows =", rows.length)
        win.toast("Импорт применён: " + rows.length + " параметров")
        dbSelectDialog.close()
    }

    visible: true
    width: 1600; height: 900
    minimumWidth: 1280
    minimumHeight: 720
    color: root.panel
    title: "MP GeoSight"
    font.family: themeIni.uiFont
    palette.window: root.panel
    palette.base: root.paper
    palette.text: root.ink
    palette.windowText: root.ink
    palette.button: root.paper
    palette.buttonText: root.ink
    palette.highlight: root.accent
    palette.highlightedText: "#FFFFFF"

    property color ink: themeIni.fg
    property color inkSoft: Qt.lighter(themeIni.fg, 1.3)
    readonly property color accent: "#E8A013"
    property color paper: themeIni.paper
    property color line: themeIni.colBorder
    property color muted: themeIni.muted
    property color panel: themeIni.panel
    property color chrome: themeIni.chrome
    readonly property color ok: "#1D8A4E"
    readonly property color bad: "#C22B2B"
    property int gutterW: timeAxis.preferredWidth
    readonly property int colGap: 2
    readonly property int sbW: 14

    property int tick: 0
    property int profilesRev: 0
    property int colRev: 0
    property bool csvSyncBusy: false
    property int infosRev: 0
    property int commentCol: -1
    property int dragCol: -1
    property int dragId: -1
    property int dragMarkerId: -1
    property bool didDrag: false
    property int pendingRemoveCol: -1
    property string colSig: ""
    property var alarmFlashSensors: []
    property int alarmPhase: 0
    property bool alarmCooldown: false  // список sensorId с активным миганием
    property bool alarmDialogShown: false

    // ---- ЛИНЕЙКА ----
    property bool rulerMode: false
    property var rulerTimes: []
    property bool dragRuler: false
    property int dragRulerIdx: -1
    readonly property var activeRulerTimes: rulerMode ? rulerTimes : []

    function rulerRemoveAt(idx) {
        var a = root.rulerTimes.slice()
        if (idx < 0 || idx >= a.length) return
        a.splice(idx, 1)
        root.rulerTimes = a
    }
    function rulerMoveIdx(idx, t) {
        var a = root.rulerTimes.slice()
        if (idx < 0 || idx >= a.length) return
        a[idx] = t
        root.rulerTimes = a
    }
    function rulerClearAll() { root.rulerTimes = [] }

    property int headerBand: 34 + chartManager.maxTraceRows * 26 + ((root.colRev, root.computeAnyLog()) ? 16 : 0)
    Timer { interval: 1000; running: true; repeat: true; onTriggered: root.tick++ }


    Timer {
        id: alarmCooldownTimer
        interval: 10000
        running: false
        repeat: false
        onTriggered: root.alarmCooldown = false
    }

    Timer {
        id: alarmFlashTimer
        interval: 500
        running: true
        repeat: true
        onTriggered: root.alarmPhase = (root.alarmPhase + 1) % 2
    }

    Timer {
        id: alarmCheckTimer
        interval: 1000
        running: true
        repeat: true
        onTriggered: {
            console.log("=== alarmCheckTimer triggered ===")
            var flashNow = []
            for (var c = 0; c < chartManager.rowCount(); ++c) {
                var traces = chartManager.tracesOf(c)
                for (var i = 0; i < traces.length; ++i) {
                    var tr = traces[i]
                    if (!tr.alarmEnabled) continue
                    var val = dataStore.value(tr.sensorId)
                    if (val < tr.alarmMin || val > tr.alarmMax) {
                        console.log("ALARM: sensorId=" + tr.sensorId + " val=" + val + " min=" + tr.alarmMin + " max=" + tr.alarmMax + " enabled=" + tr.alarmEnabled)
                        flashNow.push(tr.sensorId)
                        if (!root.alarmDialogShown && !root.alarmCooldown) {
                            console.log("SHOWING ALARM DIALOG for sensorId=" + tr.sensorId)
                            root.alarmDialogShown = true
                            root.alarmCooldown = true
                            alarmCooldownTimer.restart()
                            alarmWarningDialog.sensorTitle = tr.title
                            alarmWarningDialog.sensorValue = val.toFixed(2)
                            alarmWarningDialog.alarmMin = tr.alarmMin
                            alarmWarningDialog.alarmMax = tr.alarmMax
                            alarmWarningDialog.open()
                            root.alarmCooldown = true
                            alarmCooldownTimer.start()
                        }
                    }
                }
            }
            root.alarmFlashSensors = flashNow
        }
    }

    

    function wheelStep() { return Math.max(30, chartManager.timeWindow / 10) }
    function maxOffset() {
        return Math.min(96 * 3600, Math.max(0, dataStore.bufferedHours() * 3600 - chartManager.timeWindow))
    }
    function scroll(dir) {
        var maxOff = root.maxOffset()
        chartManager.viewOffset = Math.max(0, Math.min(maxOff,
                                                       chartManager.viewOffset + dir * root.wheelStep()))
    }
    function fmtVal(v, col) {
        return chartManager.columnLog(col) ? v.toFixed(4) : v.toFixed(2)
    }
    function hdrValue(sid, col) {
        if (chartManager.columnLog(col) && typeof dataStore.freshValue === "function")
            return Number(dataStore.freshValue(sid, 120))
            return Number(dataStore.freshValue(sid, 0))
    }
    function computeAnyLog() {
        for (var c = 0; c < chartManager.rowCount(); ++c)
            if (chartManager.columnLog(c)) return true
                return false
    }
    function decadesOf(col) {
        var lo = chartManager.columnMin(col), hi = chartManager.columnMax(col)
        if (!(lo > 0) || !(hi > lo)) return []
            var out = []
            for (var d = Math.ceil(Math.log10(lo)); d <= Math.floor(Math.log10(hi)); ++d)
                out.push(Math.pow(10, d))
                return out
    }
    function fmtDec(v) {
        return v >= 0.001 ? String(parseFloat(v.toPrecision(4))) : (v).toFixed(10).replace(/0+$/, "").replace(/\.$/, "")
    }
    function decadeRange(col) {
        var ts = chartManager.tracesOf(col)
        var mn = Infinity, mx = -Infinity
        for (var i = 0; i < ts.length; ++i) {
            var r = dataStore.rangeOf(ts[i].sensorId)
            if (r[0] > 0 && r[0] < mn) mn = r[0]
                if (r[1] > mx) mx = r[1]
        }
        if (!isFinite(mn) || mn <= 0) mn = 0.0001
            if (!isFinite(mx) || mx <= mn) mx = mn * 10000
                mn = Math.pow(10, Math.floor(Math.log10(mn)))
                mx = Math.pow(10, Math.ceil(Math.log10(mx)))
                if (mx <= mn) mx = mn * 10
                    return [mn, mx]
    }
    function toggleColumnLog(col) {
        var on = !chartManager.columnLog(col)
        chartManager.setColumnLog(col, on)
        if (on) {
            var r = decadeRange(col)
            chartManager.setColumnRange(col, r[0], r[1])
        }
        root.colRev++
        root.toast(on ? "Колонка " + (col + 1) + ": лог-шкала"
        : "Колонка " + (col + 1) + ": линейная шкала")
    }
    function applyCsvNames(notify) {
        var n = 0
        root.csvSyncBusy = true
        for (var c = 0; c < chartManager.rowCount(); ++c) {
            var ts = chartManager.tracesOf(c)
            for (var i = 0; i < ts.length; ++i) {
                var t = ts[i]
                var nm = sensorCatalog.displayName(t.sensorId)
                if (nm !== t.title) {
                    chartManager.updateTrace(c, t.id, t.sensorId, nm, t.color, t.min, t.max)
                    n++
                }
            }
        }
        root.csvSyncBusy = false
        if (notify) root.toast("Названия обновлены из Sensors.csv: " + n)
            return n
    }
    function syncWin() {
        var idx = 4
        for (var i = 0; i < winModel.count; ++i)
            if (winModel.get(i).sec === chartManager.timeWindow) idx = i
                winCombo.currentIndex = idx
    }
    function toast(msg) {
        toastLabel.text = msg
        toastLabel.opacity = 1
        toastTimer.restart()
    }
    function startComment(col) {
        root.commentCol = col
        root.toast("Кликните левой кнопкой по графику колонки " + (col + 1) + " для комментария")
    }
    function openCommentAdd(col, t, yFrac) {
        commentDialog.col = col; commentDialog.t = t; commentDialog.yFrac = yFrac; commentDialog.editId = -1
        commentText.text = ""
        commentDialog.open()
    }
    function openCommentEdit(col, cid) {
        var list = chartManager.commentsOf(col)
        for (var i = 0; i < list.length; ++i) {
            if (list[i].id === cid) {
                commentDialog.col = col; commentDialog.t = list[i].t; commentDialog.yFrac = list[i].yFrac
                commentDialog.editId = cid; commentText.text = list[i].text
                commentDialog.open(); return
            }
        }
    }
    function askRemoveColumn(i) { root.pendingRemoveCol = i; colCloseConfirm.open() }

    function availWidth() {
        var n = Math.max(1, chartManager.rowCount())
        var a = chartsHost.width - root.gutterW - root.colGap * n - root.sbW
        return (isFinite(a) && a > 0) ? a : 100 * n
    }
    function sumWeights() {
        var n = chartManager.rowCount(), sumW = 0
        for (var k = 0; k < n; ++k) {
            var w = chartManager.columnWeight(k)
            sumW += (isFinite(w) && w > 0) ? w : 1
        }
        return (isFinite(sumW) && sumW > 0) ? sumW : Math.max(1, n)
    }
    function colWidth(i) {
        var n = Math.max(1, chartManager.rowCount())
        var w = chartManager.columnWeight(i)
        if (!isFinite(w) || w <= 0) w = 1
            var cw = availWidth() * w / sumWeights()
            return (isFinite(cw) && cw >= 10) ? cw : availWidth() / n
    }
    function colX(i) {
        var x = root.gutterW + root.colGap * (i + 1)
        for (var k = 0; k < i; ++k) x += colWidth(k)
            return x
    }
    function resizeColumn(i, d) {
        var n = chartManager.rowCount()
        if (i < 0 || i >= n - 1) return
            if (!isFinite(d)) return
                var avail = availWidth()
                if (avail <= 50) return
                    var dw = d / avail * sumWeights()
                    if (!isFinite(dw)) return
                        var wi = chartManager.columnWeight(i) + dw
                        var wj = chartManager.columnWeight(i + 1) - dw
                        var minW = 0.05
                        if (wi < minW) { wj -= (minW - wi); wi = minW }
                        if (wj < minW) { wi -= (minW - wj); wj = minW }
                        chartManager.setColumnWeight(i, wi)
                        chartManager.setColumnWeight(i + 1, wj)
                        root.colRev++
    }

    component ToolButton: Button {
        id: tb
        font.pixelSize: 12
        contentItem: Text {
            text: tb.text
            color: tb.down ? "#FFFFFF" : root.ink
            font: tb.font
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }
        background: Rectangle {
            radius: 6
            implicitHeight: 30
            color: tb.down ? root.chrome : (tb.hovered ? Qt.lighter(root.panel, 1.12) : root.paper)
            border.color: tb.hovered ? root.accent : root.line
        }
    }

    component ValueBox: Rectangle {
        id: vb
        property string caption: ""
        property string val: "—"
        property color bar: root.accent
        Layout.preferredWidth: 108
        Layout.preferredHeight: 40
        color: root.paper
        border.color: root.line
        radius: 6
        Rectangle { x: 0; y: 6; width: 3; height: parent.height - 12; radius: 2; color: vb.bar }
        Column {
            anchors.centerIn: parent
            spacing: 0
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: vb.caption; font.pixelSize: 9; font.bold: true; color: root.muted
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: vb.val; font.pixelSize: 17; font.bold: true
                font.family: "Monospace"; color: root.ink
            }
        }
    }
    component ColorField: RowLayout {
        property string label: ""
        property color value: "#000000"
        property var setter: null
        spacing: 8
        Label { text: label; Layout.preferredWidth: 170 }
        Rectangle { width: 46; height: 24; radius: 3; border.color: "#777"; color: value }
        Button { text: "Выбрать…"; onClicked: colorPickerDialog.openColor(value.toString(), setter) }
    }
    component HelpP: Text {
        width: parent.width
        wrapMode: Text.Wrap
        color: root.ink
        font.pixelSize: 13
        lineHeight: 1.25
        textFormat: Text.StyledText
    }
    component HelpH: Text {
        width: parent.width
        wrapMode: Text.Wrap
        color: root.accent
        font.pixelSize: 15
        font.bold: true
    }
    component HelpSub: Text {
        width: parent.width
        wrapMode: Text.Wrap
        color: root.ink
        font.pixelSize: 13
        font.bold: true
    }
    component HelpNote: Text {
        width: parent.width
        wrapMode: Text.Wrap
        color: root.muted
        font.pixelSize: 12
        font.italic: true
        lineHeight: 1.2
    }

    component ThemedMenuItem: MenuItem {
        id: mi
        contentItem: Text {
            x: ((mi.indicator && mi.indicator.visible) ? mi.indicator.x + mi.indicator.width : 0) + 10
            width: mi.width - x - ((mi.arrow && mi.arrow.visible) ? mi.arrow.width + 6 : 10)
            anchors.verticalCenter: parent.verticalCenter
            text: mi.text
            font: mi.font
            color: mi.enabled ? root.ink : root.muted
            elide: Text.ElideRight
            verticalAlignment: Text.AlignVCenter
        }
        background: Rectangle {
            implicitHeight: 30
            radius: 4
            color: mi.highlighted ? Qt.lighter(root.panel, 1.25) : "transparent"
        }
    }



    Menu {
        id: mainMenu

        palette.text: root.ink
        palette.windowText: root.ink
        palette.buttonText: root.ink
        palette.window: root.paper
        palette.base: root.paper
        palette.button: root.paper
        palette.highlight: Qt.lighter(root.panel, 1.25)
        palette.highlightedText: root.ink
        palette.brightText: "#FFFFFF"
        palette.mid: root.muted
    width: 300
    title: "Меню"
    background: Rectangle { color: root.paper; border.color: root.line; radius: 6 }
    ThemedMenuItem { text: "Редактор Sensors.csv…"; onTriggered: sensorsDialog.openEditor() }
    ThemedMenuItem { text: "Импорт из Sensors.DB…"; onTriggered: win.importDb() }
    ThemedMenuItem { text: "Настройки подключения…"; onTriggered: settingsDialog.open() }
    ThemedMenuItem { text: "Оформление…"; onTriggered: themeDialog.open() }
    MenuSeparator { }
    Menu {
        width: 300
        title: "Профили (.cfg)"
        background: Rectangle { color: root.paper; border.color: root.line; radius: 6 }
        ThemedMenuItem { text: "Сохранить профиль…"; onTriggered: libSave.open() }
        ThemedMenuItem { text: "Путь к профилям"; onTriggered: pathLoad.open() }
        MenuSeparator { }
        Menu {
            width: 300
            id: libMenu
            title: "Загрузить профиль колонок"
            onAboutToShow: root.profilesRev++
            background: Rectangle { color: root.paper; border.color: root.line; radius: 6 }
            Instantiator {
                model: (root.profilesRev, chartManager.profileNames())
                delegate: ThemedMenuItem {
                    required property var modelData
                    text: modelData
                    onTriggered: {
                        if (chartManager.importFromFile(chartManager.profilePath(modelData))) {
                            root.profilesRev++
                            root.toast("Профиль применён: " + modelData)
                        } else root.toast("Ошибка: " + chartManager.lastError())
                    }
                }
                onObjectAdded: function(i, o) { libMenu.insertItem(i, o) }
                onObjectRemoved: function(i, o) { libMenu.removeItem(o) }
            }
            ThemedMenuItem { text: "(нет сохранённых профилей)"; enabled: false; visible: chartManager.profileNames().length === 0 }
        }
    }
    MenuSeparator { }
    ThemedMenuItem {
        id: rulerItem
        checkable: true
        checked: root.rulerMode
        text: (checked ? "✓  " : "     ") + "Линейки или Метки"
        onTriggered: {
            root.rulerMode = checked
            if (!checked) root.rulerClearAll()
                root.toast(checked ? "Линейка: двойной клик ставит метки на всех параметрах всех колонок"
                : "Обычные Метки")
        }
    }
    ThemedMenuItem {
        text: "Убрать все линейки"
        enabled: root.rulerTimes.length > 0
        onTriggered: root.rulerClearAll()
    }
    MenuSeparator { }
    ThemedMenuItem {
        text: "Обновить названия из Sensors.csv"
        onTriggered: {
            if (sensorCatalog.reloadCsv()) root.applyCsvNames(true)
                else root.toast("Sensors.csv не найден рядом с программой")
        }
    }
    ThemedMenuItem { text: "Переподключиться"; onTriggered: { networkManager.reconnect(); root.toast("Переподключение к " + networkManager.serverIP + " …") } }
    ThemedMenuItem {
        id: autoItem
        checkable: true
        checked: networkManager.autoConnect
        text: (checked ? "✓  " : "     ") + "Автоподключение при запуске"
        onTriggered: networkManager.autoConnect = checked
    }
    MenuSeparator { }
    ThemedMenuItem { text: "Помощь…"; onTriggered: helpDialog.open() }
    MenuSeparator { }
    ThemedMenuItem { text: "О программе…"; onTriggered: aboutDialog.open() }
    ThemedMenuItem { text: "Выход"; onTriggered: Qt.quit() }
        }

    header: Rectangle {
        height: 56
        color: root.panel
        border.color: root.line
        RowLayout {
            anchors.fill: parent
            anchors.margins: 8
            spacing: 8

            ToolButton {
                id: btnMenu
                text: "Меню"
                font.pixelSize: 12
                Layout.preferredHeight: 30
                onClicked: mainMenu.popup(btnMenu, Qt.point(0, btnMenu.height))
            }
            Rectangle {
                Layout.preferredHeight: 30
                Layout.preferredWidth: 150
                radius: 6
                color: networkManager.connected ? "#E4F4EA" : "#FBE9E9"
                border.color: networkManager.connected ? root.ok : root.bad
                RowLayout {
                    anchors.centerIn: parent
                    spacing: 6
                    Rectangle { Layout.preferredWidth: 9; Layout.preferredHeight: 9; radius: 5
                        color: networkManager.connected ? root.ok : root.bad }
                        Label { text: networkManager.connected ? "Подключено" : "Нет связи"
                            color: networkManager.connected ? root.ok : root.bad
                            font.pixelSize: 12; font.bold: true }
                }
            }
            Label { text: networkManager.serverIP; color: root.inkSoft; font.pixelSize: 12; font.family: "Monospace" }
            Label {
                text: chartManager.viewOffset > 0 ? "АРХИВ −" + (chartManager.viewOffset / 60).toFixed(0) + "м" : "LIVE"
                color: chartManager.viewOffset > 0 ? root.bad : root.ok
                font.bold: true; font.pixelSize: 12
            }
            ToolButton { text: "К реальному времени"; visible: chartManager.viewOffset > 0; onClicked: chartManager.viewOffset = 0 }
            Rectangle {
                visible: root.rulerMode
                Layout.preferredHeight: 26
                Layout.preferredWidth: 118
                radius: 6
                color: root.rulerTimes.length > 0 ? "#FDECEA" : "#FDF3DC"
                border.color: root.rulerTimes.length > 0 ? "#E03A2F" : root.accent
                Label {
                    anchors.centerIn: parent
                    font.pixelSize: 11; font.bold: true
                    color: root.rulerTimes.length > 0 ? "#E03A2F" : "#8A6410"
                    text: root.rulerTimes.length > 0 ? ("ЛИНЕЙКИ: " + root.rulerTimes.length) : "ЛИНЕЙКА"
                }
            }
            Item { Layout.fillWidth: true }
            Label { text: "Окно:"; color: root.ink; font.pixelSize: 12 }
            ComboBox {
                id: winCombo
                Layout.preferredWidth: 110
                textRole: "label"
                font.pixelSize: 12
                model: ListModel {
                    id: winModel
                    ListElement { label: "1 минута";  sec: 60 }
                    ListElement { label: "2 минуты";  sec: 120 }
                    ListElement { label: "5 минут";   sec: 300 }
                    ListElement { label: "10 минут";  sec: 600 }
                    ListElement { label: "15 минут";  sec: 900 }
                    ListElement { label: "20 минут";  sec: 1200 }
                    ListElement { label: "30 минут";  sec: 1800 }
                    ListElement { label: "60 минут";  sec: 3600 }
                    ListElement { label: "2 часа";    sec: 7200 }
                    ListElement { label: "3 часа";    sec: 10800 }
                    ListElement { label: "4 часа";    sec: 14400 }
                    ListElement { label: "6 часов";   sec: 21600 }
                    ListElement { label: "12 часов";  sec: 43200 }
                    ListElement { label: "24 часа";   sec: 86400 }
                }
                onActivated: function(i) { chartManager.timeWindow = winModel.get(i).sec }
                Component.onCompleted: root.syncWin()
                background: Rectangle { radius: 6; color: root.paper; border.color: winCombo.hovered ? root.accent : root.line }
                popup: Popup {
                    y: winCombo.height + 2
                    width: winCombo.width
                    height: Math.min(winModel.count * 30 + 8, root.height - 140)
                    background: Rectangle { color: root.paper; border.color: root.line; radius: 6 }
                    contentItem: ListView {
                        clip: true
                        model: winModel
                        currentIndex: winCombo.highlightedIndex
                        delegate: ItemDelegate {
                            width: winCombo.width
                            height: 30
                            required property var model
                            required property int index
                            contentItem: Text { text: model.label; color: root.ink; font.pixelSize: 12; verticalAlignment: Text.AlignVCenter; leftPadding: 10 }
                            background: Rectangle { color: highlighted ? Qt.lighter(root.panel, 1.25) : "transparent" }
                            onClicked: {
                                winCombo.currentIndex = index
                                chartManager.timeWindow = winModel.get(index).sec
                                winCombo.popup.close()
                            }
                        }
                    }
                }
            }
            ToolButton { text: "+ Колонка"; onClicked: chartManager.addColumn() }
            ValueBox {
                caption: "ЗАБОЙ, м"
                bar: root.accent
                val: (root.tick, dataStore.secondsSinceUpdate() < 0 ? "—" : Number(dataStore.value(chartManager.depthSensorId)).toFixed(2))
            }
            ValueBox {
                caption: "СВЕЧИ, шт"
                bar: "#C22B2B"
                val: (root.tick, dataStore.secondsSinceUpdate() < 0 ? "—"
                : Number(dataStore.value(chartManager.standsSensorId)).toFixed(1))
            }
            ValueBox {
                caption: "ДОЛОТО, м"
                bar: root.inkSoft
                val: (root.tick, dataStore.secondsSinceUpdate() < 0 ? "—" : Number(dataStore.value(chartManager.bitSensorId)).toFixed(2))
            }
            Repeater {
                model: 3
                delegate: Rectangle {
                    id: infoHdr
                    required property int index
                    Layout.preferredWidth: 92
                    Layout.preferredHeight: 40
                    color: root.paper
                    border.color: root.line
                    radius: 6
                    property var info: (root.infosRev, chartManager.infos())[infoHdr.index]
                    Rectangle { x: 0; y: 6; width: 3; height: parent.height - 12; radius: 2; color: "#00B8A9" }
                    Column {
                        anchors.centerIn: parent
                        spacing: 0
                        Text {
                            width: parent.width - 8
                            horizontalAlignment: Text.AlignHCenter
                            elide: Text.ElideRight
                            text: info.title
                            font.pixelSize: 8; font.bold: true; color: root.muted
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: (root.tick, info.sensorId > 0 && dataStore.secondsSinceUpdate() >= 0
                            ? Number(dataStore.value(info.sensorId)).toFixed(info.decimals) + " " + info.unit : "—")
                            font.pixelSize: 15; font.bold: true; font.family: "Monospace"; color: root.ink
                        }
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onDoubleClicked: infoDialog.openFor(infoHdr.index)
                    }
                    Text { anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 3
                        text: "⚙"; font.pixelSize: 8; color: root.muted }
                }
            }
            Rectangle {
                Layout.preferredWidth: 96; Layout.preferredHeight: 40
                color: root.paper; border.color: root.line; radius: 6
                Text { id: clock; anchors.centerIn: parent; font.pixelSize: 32; font.bold: true; color: root.ink }
                Timer { interval: 1000; running: true; repeat: true; triggeredOnStart: true
                    onTriggered: clock.text = Qt.formatTime(new Date(), "hh:mm") }
            }
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 4
        spacing: 2

        Item {
            id: headersHost
            Layout.fillWidth: true
            Layout.preferredHeight: root.headerBand
            Layout.minimumHeight: root.headerBand
            Layout.maximumHeight: root.headerBand

            Rectangle {
                x: 0; y: 0
                width: root.gutterW
                height: parent.height
                color: root.panel
                border.color: root.line
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 4
                    height: parent.height - 8
                    spacing: 6
                    Text {
                        text: "Глубина".split("").join("\n")
                        font.pixelSize: 10; font.bold: true; color: root.ink
                        horizontalAlignment: Text.AlignHCenter
                        lineHeight: 1.0
                        fontSizeMode: Text.VerticalFit
                        height: parent.height
                    }
                    Text {
                        text: "Время".split("").join("\n")
                        font.pixelSize: 10; font.bold: true; color: root.ink
                        horizontalAlignment: Text.AlignHCenter
                        lineHeight: 1.0
                        fontSizeMode: Text.VerticalFit
                        height: parent.height
                    }
                }

            }

            Repeater {
                model: chartManager
                delegate: Rectangle {
                    id: hdrRect
                    required property var modelData
                    required property int index
                    x: (root.colRev, root.colX(index))
                    y: 0
                    width: (root.colRev, root.colWidth(index))
                    height: parent.height
                    color: root.paper
                    border.color: themeIni.colBorder

                    Column {
                        anchors.fill: parent
                        anchors.margins: 2
                        spacing: 2

                        Row {
                            width: parent.width
                            height: 22
                            spacing: 4
                            Text {
                                text: "Колонка " + (hdrRect.index + 1) + ((root.colRev, chartManager.columnLog(hdrRect.index)) ? " · log" : "")
                                font.pixelSize: 10; font.bold: true; color: root.ink
                                anchors.verticalCenter: parent.verticalCenter
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onDoubleClicked: colDialog.openFor(hdrRect.index)
                                }
                            }
                            ToolButton { text: "+ параметр"; font.pixelSize: 9; height: 20; anchors.verticalCenter: parent.verticalCenter
                                onClicked: traceDialog.openAdd(hdrRect.index) }
                                ToolButton { text: "💬"; font.pixelSize: 9; height: 20; anchors.verticalCenter: parent.verticalCenter
                                    onClicked: root.startComment(hdrRect.index) }
                                    ToolButton { text: "×"; font.pixelSize: 9; height: 20; anchors.verticalCenter: parent.verticalCenter
                                        onClicked: root.askRemoveColumn(hdrRect.index) }
                        }

                        Repeater {
                            model: hdrRect.modelData
                            delegate: Rectangle {
                                required property var modelData
                                width: parent ? parent.width : 0
                                height: 26
                                color: chartManager.selectedSensor === modelData.sensorId ? "#FFF3DD" : "transparent"
                                border.color: chartManager.selectedSensor === modelData.sensorId ? root.accent : "transparent"
                                border.width: 1

                                Column {
                                    anchors.fill: parent
                                    spacing: 0
                                    Rectangle {
                                        width: parent.width; height: 14; radius: 2
                                        color: root.alarmFlashSensors.indexOf(modelData.sensorId) >= 0
                                               ? ((Math.floor(root.tick * 2) % 2 === 0) ? "#FF4444" : "transparent")
                                               : "transparent"
                                        Text {
                                            anchors.fill: parent; anchors.leftMargin: 2
                                            font.pixelSize: chartManager.headerFontPx; font.bold: true
                                            color: modelData.color
                                            text: (root.tick, modelData.title + (sensorCatalog.displayUnit(modelData.sensorId) ? " (" + sensorCatalog.displayUnit(modelData.sensorId) + ")" : "") + " = " +
                                                   root.fmtVal(root.hdrValue(modelData.sensorId, hdrRect.index), hdrRect.index))
                                            elide: Text.ElideRight; verticalAlignment: Text.AlignVCenter
                                        }
                                    }
                                    Row {
                                        width: parent.width
                                        height: 10
                                        spacing: 0
                                        visible: !(root.colRev, chartManager.columnLog(hdrRect.index))
                                        Repeater {
                                            model: 5
                                            delegate: Text {
                                                required property int index
                                                width: (parent ? parent.width : 0) / 5
                                                font.pixelSize: 7
                                                color: root.muted
                                                horizontalAlignment: index === 0 ? Text.AlignLeft : index === 4 ? Text.AlignRight : Text.AlignHCenter
                                                text: (modelData.min + (modelData.max - modelData.min) * index / 4).toFixed(1)
                                            }
                                        }
                                    }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                                    onDoubleClicked: traceDialog.openEdit(hdrRect.index, modelData)
                                    onClicked: function(m) {
                                        if (m.button === Qt.RightButton) rowMenu.popup()
                                            else chartManager.selectedSensor = modelData.sensorId
                                    }
                                }
                                Menu {
                                    width: 300
                                    id: rowMenu
                                    palette.text: root.ink
                                    palette.highlight: Qt.lighter(root.panel, 1.25)
                                    background: Rectangle { color: root.paper; border.color: themeIni.colBorder; radius: 6 }
                                    ThemedMenuItem { text: "Изменить…"; onTriggered: traceDialog.openEdit(hdrRect.index, modelData) }
                                    ThemedMenuItem { text: "Убрать"; onTriggered: chartManager.removeTrace(hdrRect.index, modelData.id) }
                                }
                            }
                        }

                        Item {
                            visible: (root.colRev, chartManager.columnLog(hdrRect.index))
                            width: parent.width
                            height: 14
                            Repeater {
                                model: (root.colRev, root.decadesOf(hdrRect.index))
                                delegate: Text {
                                    required property var modelData
                                    x: parent ? (Math.log10(modelData) - Math.log10(chartManager.columnMin(hdrRect.index))) /
                                    (Math.log10(chartManager.columnMax(hdrRect.index)) - Math.log10(chartManager.columnMin(hdrRect.index))) *
                                    (parent.width - 34) : 0
                                    font.pixelSize: 7
                                    color: root.muted
                                    text: root.fmtDec(modelData)
                                }
                            }
                        }
                    }
                }
            }
        }

        Item {
            id: chartsHost
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumHeight: 200

            TimeAxis {
                id: timeAxis
                x: 0; y: 0
                width: root.gutterW
                height: parent.height
                fontPx: Math.max(9, chartManager.headerFontPx - 3)
                store: dataStore
                windowSeconds: chartManager.timeWindow
                depthSensorId: chartManager.depthSensorId
                toolDepthSensorId: 115
                offsetSeconds: chartManager.viewOffset
                bgColor: themeIni.panel
                fgColor: themeIni.fg
            }
            MouseArea {
                id: axisZoom
                x: 0; y: 0
                width: root.gutterW
                height: parent.height
                z: 6
                acceptedButtons: Qt.LeftButton
                hoverEnabled: true
                cursorShape: Qt.SizeVerCursor
                property real startY: 0
                property int startWin: 900
                property real startOff: 0
                property real frac: 0.5
                onPressed: function(m) {
                    startY = m.y
                    startWin = chartManager.timeWindow
                    startOff = chartManager.viewOffset
                    frac = Math.max(0.0, Math.min(1.0, m.y / height))
                }
                onPositionChanged: function(m) {
                    if (!pressed) return
                    const dy = m.y - startY
                    var w = Math.round(startWin * Math.pow(2, -dy / 120))
                    w = Math.max(30, Math.min(86400, w))
                    var vo = startOff + (startWin - w) * (1 - frac)
                    vo = Math.max(0, Math.min(root.maxOffset(), vo))
                    chartManager.viewOffset = Math.round(vo)
                    chartManager.setTimeWindowLive(w)
                }
                onWheel: function(w) {
                    const f = w.angleDelta.y > 0 ? 1 / 1.25 : 1.25
                    const fracHere = Math.max(0.0, Math.min(1.0, w.y / height))
                    const oldW = chartManager.timeWindow
                    const newW = Math.max(30, Math.min(86400, Math.round(oldW * f)))
                    var vo = chartManager.viewOffset + (oldW - newW) * (1 - fracHere)
                    vo = Math.max(0, Math.min(root.maxOffset(), vo))
                    chartManager.viewOffset = Math.round(vo)
                    chartManager.setTimeWindowLive(newW)
                    chartManager.saveNow()
                }
                onReleased: { chartManager.saveNow() }
            }


            Item {
                id: archiveScroll
                z: 5
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                width: root.sbW

                property real maxOff: (root.tick, root.maxOffset())
                property real trackTop: root.sbW
                property real trackH: Math.max(1, parent.height - 2 * root.sbW)
                property real frac: maxOff > 0 ? Math.min(1, chartManager.viewOffset / maxOff) : 0
                property real thumbH: Math.max(28, trackH * (maxOff > 0 ? chartManager.timeWindow / (maxOff + chartManager.timeWindow) : 1))
                property real thumbY: trackTop + (1 - frac) * (trackH - thumbH)

                Rectangle {
                    x: 2; y: archiveScroll.trackTop
                    width: root.sbW - 4
                    height: archiveScroll.trackH
                    radius: (root.sbW - 4) / 2
                    color: Qt.darker(root.panel, 1.15)
                    border.color: root.line
                    MouseArea {
                        anchors.fill: parent
                        onClicked: function(m) {
                            var range = archiveScroll.trackH - archiveScroll.thumbH
                            if (range <= 0) return
                                var f = (m.y - archiveScroll.thumbH / 2) / range
                                chartManager.viewOffset = Math.max(0, Math.min(archiveScroll.maxOff, (1 - f) * archiveScroll.maxOff))
                        }
                    }
                }
                Rectangle {
                    x: 0; y: 0; width: root.sbW; height: root.sbW
                    color: upMa.pressed ? root.accent : (upMa.containsMouse ? "#FDF3DC" : "transparent")
                    Text { anchors.centerIn: parent; text: "▲"; font.pixelSize: 8; color: root.inkSoft }
                    MouseArea { id: upMa; anchors.fill: parent; hoverEnabled: true; onClicked: root.scroll(1) }
                }
                Rectangle {
                    x: 0; y: parent.height - root.sbW; width: root.sbW; height: root.sbW
                    color: dnMa.pressed ? root.accent : (dnMa.containsMouse ? "#FDF3DC" : "transparent")
                    Text { anchors.centerIn: parent; text: "▼"; font.pixelSize: 8; color: root.inkSoft }
                    MouseArea { id: dnMa; anchors.fill: parent; hoverEnabled: true; onClicked: root.scroll(-1) }
                }
                Rectangle {
                    id: sbThumb
                    x: 2
                    y: archiveScroll.thumbY
                    width: root.sbW - 4
                    height: archiveScroll.thumbH
                    radius: (root.sbW - 4) / 2
                    color: sbDrag.active ? root.accent : (sbHover.containsMouse ? root.inkSoft : Qt.lighter(root.panel, 1.7))
                    border.color: root.ink
                    border.width: 1
                    MouseArea { id: sbHover; anchors.fill: parent; hoverEnabled: true
                        acceptedButtons: Qt.NoButton; cursorShape: Qt.SizeVerCursor }
                        DragHandler {
                            id: sbDrag
                            target: null
                            property real startOffset: 0
                            onActiveChanged: { if (active) startOffset = chartManager.viewOffset }
                            onCentroidChanged: {
                                if (!active) return
                                    var range = archiveScroll.trackH - archiveScroll.thumbH
                                    if (range <= 0) return
                                        var dy = centroid.position.y - centroid.pressPosition.y
                                        var off = startOffset - dy / range * archiveScroll.maxOff
                                        chartManager.viewOffset = Math.max(0, Math.min(archiveScroll.maxOff, off))
                            }
                        }
                }
                Rectangle {
                    visible: chartManager.viewOffset > 0
                    anchors.right: parent.left
                    anchors.rightMargin: 4
                    y: archiveScroll.thumbY
                    width: 64; height: 18; radius: 4
                    color: root.ink
                    Text { anchors.centerIn: parent; color: "#FFFFFF"; font.pixelSize: 10; font.family: "Monospace"
                        text: "−" + (chartManager.viewOffset / 60).toFixed(0) + "м" }
                }
            }

            Repeater {
                id: chartsRep
                model: chartManager
                delegate: Rectangle {
                    id: colRect
                    required property var modelData
                    required property int index
                    x: (root.colRev, root.colX(index))
                    y: 0
                    width: (root.colRev, root.colWidth(index))
                    height: parent.height
                    color: themeIni.chartBg
                    border.color: themeIni.colBorder

                    GeoChart {
                        id: geoChart
                        anchors.fill: parent
                        anchors.margins: 0
                        store: dataStore
                        bgColor: themeIni.chartBg
                        gridColor: themeIni.gridColor
                        fontFamily: themeIni.uiFont
                        traces: colRect.modelData
                        windowSeconds: chartManager.timeWindow
                        offsetSeconds: chartManager.viewOffset
                        logScale: (root.colRev, chartManager.columnLog(colRect.index))
                        sharedMin: (root.colRev, chartManager.columnMin(colRect.index))
                        sharedMax: (root.colRev, chartManager.columnMax(colRect.index))
                        columnIndex: colRect.index
                        comments: (root.colRev, chartManager.commentsOf(colRect.index))
                        fontPx: Math.max(9, chartManager.headerFontPx - 3)
                        rulerTimes: root.activeRulerTimes
                    }

                    MouseArea {
                        id: plotMA
                        anchors.fill: parent
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        hoverEnabled: true
                        cursorShape: root.rulerMode && geoChart.rulerIndexAt(plotMA.mouseY) >= 0 ? Qt.SizeVerCursor : Qt.ArrowCursor
                        onWheel: function(w) { root.scroll(w.angleDelta.y > 0 ? 1 : -1) }

                        onPressed: function(m) {
                            if (m.button !== Qt.LeftButton) return
                                var pt = geoChart.mapFromItem(plotMA, m.x, m.y)
                                if (root.rulerMode) {
                                        var ri = geoChart.rulerIndexAt(pt.y)
                                        if (ri >= 0) {
                                            root.dragRuler = true
                                            root.dragRulerIdx = ri
                                            root.didDrag = false
                                            return
                                        }
                                }
                                var cid = geoChart.commentAt(pt.x, pt.y)
                                var mid = geoChart.markerAt(pt.x, pt.y)
                                if (cid >= 0) {
                                    root.dragCol = colRect.index
                                    root.dragId = cid
                                    root.didDrag = false
                                    geoChart.highlightComment = cid
                                } else if (mid >= 0) {
                                    root.dragCol = colRect.index
                                    root.dragMarkerId = mid
                                    root.didDrag = false
                                }
                        }

                        onPositionChanged: function(m) {
                            if (root.dragRuler) {
                                var pt0 = geoChart.mapFromItem(plotMA, m.x, m.y)
                                root.rulerMoveIdx(root.dragRulerIdx, geoChart.commentCoords(pt0.x, pt0.y)[0])
                                root.didDrag = true
                                return
                            }
                            if (root.dragId >= 0) {
                                var pt = geoChart.mapFromItem(plotMA, m.x, m.y)
                                var cc = geoChart.commentCoords(pt.x, pt.y)
                                chartManager.moveComment(root.dragCol, root.dragId, cc[0], cc[1])
                                root.didDrag = true
                            } else if (root.dragMarkerId >= 0) {
                                var pt2 = geoChart.mapFromItem(plotMA, m.x, m.y)
                                var cc2 = geoChart.commentCoords(pt2.x, pt2.y)
                                geoChart.moveMarker(root.dragMarkerId, cc2[0])
                                root.didDrag = true
                            }
                        }

                        onReleased: function(m) {
                            if (root.dragRuler) { root.dragRuler = false; root.dragRulerIdx = -1; return }
                            if (root.dragId >= 0) {
                                chartManager.saveNow()
                                geoChart.highlightComment = -1
                                root.dragId = -1
                            } else if (root.dragMarkerId >= 0) {
                                root.dragMarkerId = -1
                            }
                        }

                        onDoubleClicked: function(m) {
                            if (m.button !== Qt.LeftButton) return
                                var pt = geoChart.mapFromItem(plotMA, m.x, m.y)
                                if (root.rulerMode) {
                                    if (geoChart.rulerIndexAt(pt.y) < 0)
                                        root.rulerTimes = root.rulerTimes.concat([geoChart.commentCoords(pt.x, pt.y)[0]])
                                    return
                                }
                                var cid = geoChart.commentAt(pt.x, pt.y)
                                if (cid >= 0) root.openCommentEdit(colRect.index, cid)
                                    else geoChart.addMarkerAt(pt.x, pt.y, chartManager.selectedSensor)
                        }

                        onClicked: function(m) {
                            if (root.didDrag) { root.didDrag = false; return }
                            var pt = geoChart.mapFromItem(plotMA, m.x, m.y)
                            if (m.button === Qt.RightButton) {
                                if (root.rulerMode) {
                                    var ridx = geoChart.rulerIndexAt(pt.y)
                                    if (ridx >= 0) { root.rulerRemoveAt(ridx); return }
                                }
                                if (!geoChart.removeMarkerAt(pt.x, pt.y)) {
                                    var cid = geoChart.commentAt(pt.x, pt.y)
                                    if (cid >= 0) { chartManager.removeComment(colRect.index, cid); root.toast("Комментарий удалён") }
                                }
                            } else if (m.button === Qt.LeftButton && root.commentCol === colRect.index) {
                                var cc = geoChart.commentCoords(pt.x, pt.y)
                                root.commentCol = -1
                                root.openCommentAdd(colRect.index, cc[0], cc[1])
                            }
                        }
                    }

                    Rectangle {
                        z: 2
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        width: 8
                        color: resizeDrag.active ? root.accent
                        : (resizeHover.containsMouse ? "#66E8A013" : "transparent")
                        MouseArea {
                            id: resizeHover
                            anchors.fill: parent
                            hoverEnabled: true
                            acceptedButtons: Qt.NoButton
                            cursorShape: Qt.SizeHorCursor
                        }
                        DragHandler {
                            id: resizeDrag
                            target: null
                            property real lastX: 0
                            onActiveChanged: {
                                if (active) lastX = centroid.position.x
                                    else chartManager.saveNow()
                            }
                            onCentroidChanged: {
                                if (!active) return
                                    var d = centroid.position.x - lastX
                                    lastX = centroid.position.x
                                    root.resizeColumn(colRect.index, d)
                            }
                        }
                    }
                }
            }
        }
    }

    footer: Rectangle {
        height: 26
        color: root.panel
        border.color: root.line
        RowLayout {
            anchors.fill: parent
            anchors.margins: 6
            spacing: 10
            Label { text: networkManager.connected ? "● Подключено" : "○ Отключено"
                color: networkManager.connected ? root.ok : root.bad; font.pixelSize: 12 }
                Label {
                    color: root.muted; font.pixelSize: 11
                    text: root.rulerMode
                    ? "Линейка: двойной клик — метки на всех параметрах. Тяните линию ЛКМ. ПКМ по линии — убрать."
                    : "Колесо — архив. Двойной клик — метка (тянуть ЛКМ). Тяните правый край колонки — ширина. Шкала времени: ЛКМ вниз/вверх — растянуть/сжать, колесо над шкалой — зум."
                }
                Label {
                    id: toastLabel
                    opacity: 0
                    color: root.inkSoft
                    font.pixelSize: 12
                    font.bold: true
                    Behavior on opacity { NumberAnimation { duration: 300 } }
                    Timer { id: toastTimer; interval: 2600; onTriggered: toastLabel.opacity = 0 }
                }
                Item { Layout.fillWidth: true }
                Label {
                    id: srvLabel
                    color: root.muted
                    font.pixelSize: 12
                    Timer {
                        interval: 1000; running: true; repeat: true; triggeredOnStart: true
                        onTriggered: {
                            var age = dataStore.secondsSinceUpdate()
                            srvLabel.text = age < 0 ? "Сервер: нет данных"
                            : "Время сервера: " + dataStore.serverTimeString() + "  (срез " + Math.round(age) + " с назад)  ·  буфер " + dataStore.bufferedHours().toFixed(1) + " ч"
                        }
                    }
                }
        }
    }

    Settings {
        id: themeIni
        fileName: chartManager.appDir() + "/theme.ini"
        category: "theme"
        property string chartBg: "#FFFFFF"
        property string gridColor: "#BBBBBB"
        property string colBorder: "#B9C4CE"
        property string uiFont: ""
        property string fg: "#12314E"
        property string muted: "#6B7A88"
        property string panel: "#F4F6F8"
        property string paper: "#FFFFFF"
        property string chrome: "#12314E"
    }
    Settings {
        id: uiSettings
        category: "ui"
        property bool rulerMode: false
    }

    Component.onCompleted: {
        root.rulerMode = uiSettings.rulerMode
        if (sensorCatalog.hasCsv()) root.applyCsvNames(false)
    }
    onRulerModeChanged: uiSettings.rulerMode = rulerMode

    Connections {
        target: chartManager
        function onConfigChanged() {
            root.syncWin()
            root.infosRev++
            var sig = chartManager.rowCount() + "|"
            for (var i = 0; i < chartManager.rowCount(); ++i)
                sig += chartManager.columnLog(i) + "," + chartManager.columnMin(i) + "," +
                chartManager.columnMax(i) + "," + chartManager.columnWeight(i) + ";"
                if (sig !== root.colSig) { root.colSig = sig; root.colRev++ }
        }
    }

    Dialog {
        id: alarmWarningDialog
        property string sensorTitle: ""
        property string sensorValue: ""
        property double alarmMin: 0
        property double alarmMax: 0
        title: "Выход за границы"
        modal: true
        width: 420
        anchors.centerIn: Overlay.overlay
        standardButtons: Dialog.Ok
        onAccepted: root.alarmDialogShown = false
        contentItem: ColumnLayout {
            spacing: 8
            Label { text: "Параметр: " + alarmWarningDialog.sensorTitle; font.bold: true; color: root.bad; Layout.fillWidth: true }
            Label { text: "Текущее значение: " + alarmWarningDialog.sensorValue; font.family: "Monospace"; Layout.fillWidth: true }
            Label { text: "Допустимо: " + alarmWarningDialog.alarmMin.toFixed(2) + " ... " + alarmWarningDialog.alarmMax.toFixed(2)
                    color: root.muted; Layout.fillWidth: true }
        }
    }

    Dialog {
        id: sensorsDialog
        title: "Редактор Sensors.csv"
        modal: true
        width: 760; height: 560
        anchors.centerIn: Overlay.overlay
        property var rows: []
        function openEditor() {
            var src = sensorCatalog.csvSensors(); var a = []
            for (var i = 0; i < src.length; ++i) {
                var s = src[i]
                a.push({ id: s.id, name: s.name, unit: s.unit || "",
                         mn: sensorCatalog.displayMin(s.id), mx: sensorCatalog.displayMax(s.id) })
            }
            rows = a; open()
        }
        function commit(i, r) { var a = rows; a[i] = r; rows = a }
        function addRow() {
            var mx = 0; for (var i = 0; i < rows.length; ++i) mx = Math.max(mx, rows[i].id)
            rows = rows.concat([{ id: mx + 1, name: "", unit: "", mn: 0, mx: 100 }])
        }
        function removeRow(i) { rows = rows.filter(function(_, k) { return k !== i }) }
        function save() {
            if (sensorCatalog.saveCsv(rows)) { win.toast("Sensors.csv сохранён"); close() }
            else win.toast("Не удалось записать Sensors.csv")
        }
        contentItem: ColumnLayout {
            spacing: 8
            RowLayout {
                Layout.fillWidth: true
                Label { text: "Код"; Layout.preferredWidth: 70; font.bold: true }
                Label { text: "Название"; Layout.fillWidth: true; font.bold: true }
                Label { text: "Ед."; Layout.preferredWidth: 70; font.bold: true }
                Label { text: "Мин"; Layout.preferredWidth: 80; font.bold: true }
                Label { text: "Макс"; Layout.preferredWidth: 80; font.bold: true }
                Item { Layout.preferredWidth: 34 }
            }
            ListView {
                id: sview
                Layout.fillWidth: true; Layout.fillHeight: true
                clip: true
                model: sensorsDialog.rows
                ScrollBar.vertical: ScrollBar {}
                delegate: RowLayout {
                    required property var modelData
                    required property int index
                    width: sview.width
                    spacing: 6
                    TextField { Layout.preferredWidth: 70; text: String(modelData.id)
                        onEditingFinished: { var r = modelData; r.id = parseInt(text) || r.id; sensorsDialog.commit(index, r) } }
                    TextField { Layout.fillWidth: true; text: modelData.name
                        onEditingFinished: { var r = modelData; r.name = text; sensorsDialog.commit(index, r) } }
                    TextField { Layout.preferredWidth: 70; text: modelData.unit
                        onEditingFinished: { var r = modelData; r.unit = text; sensorsDialog.commit(index, r) } }
                    TextField { Layout.preferredWidth: 80; text: String(modelData.mn)
                        onEditingFinished: { var r = modelData; r.mn = parseFloat(text) || 0; sensorsDialog.commit(index, r) } }
                    TextField { Layout.preferredWidth: 80; text: String(modelData.mx)
                        onEditingFinished: { var r = modelData; r.mx = parseFloat(text) || 0; sensorsDialog.commit(index, r) } }
                    Button { text: "×"; Layout.preferredWidth: 34; onClicked: sensorsDialog.removeRow(index) }
                }
            }
            RowLayout {
                Layout.fillWidth: true
                Button { text: "+ параметр"; onClicked: sensorsDialog.addRow() }
                Item { Layout.fillWidth: true }
                Button { text: "Отмена"; onClicked: sensorsDialog.close() }
                Button { text: "Сохранить"; highlighted: true; onClicked: sensorsDialog.save() }
            }
        }
    }
    Dialog {
        id: dbReplaceConfirm
        title: "Импорт Sensors.DB"
        modal: true; width: 500
        anchors.centerIn: Overlay.overlay
        contentItem: Text {
            width: 460; wrapMode: Text.Wrap; color: win.ink; font.pixelSize: 13
            text: "В Sensors.csv уже есть параметры (" + sensorCatalog.csvSensors().length + "). Импортировать все параметры из Sensors.DB (" + win.dbRows.length + ") с полной заменой текущих названий?"
        }
        footer: DialogButtonBox {
            Button { text: "Заменить все"; DialogButtonBox.buttonRole: DialogButtonBox.AcceptRole
                onClicked: { var okR = sensorCatalog.saveCsv(win.dbRows); console.log("replace-all: saveCsv =", okR);
                    win.toast(okR ? "Импортировано " + win.dbRows.length : "Не удалось записать Sensors.csv"); dbReplaceConfirm.close() } }
            Button { text: "Выбрать…"; DialogButtonBox.buttonRole: DialogButtonBox.ActionRole
                onClicked: { dbReplaceConfirm.close(); dbSelectDialog.open() } }
            Button { text: "Отмена"; DialogButtonBox.buttonRole: DialogButtonBox.RejectRole; onClicked: dbReplaceConfirm.close() }
        }
    }
    Dialog {
        id: dbSelectDialog
        title: "Выбор параметров из Sensors.DB"
        modal: true; width: 920; height: 560
        anchors.centerIn: Overlay.overlay
        contentItem: ColumnLayout {
            spacing: 8
            RowLayout {
                Layout.fillWidth: true; spacing: 6
                Label { text: "Для всех:"; color: root.muted; font.pixelSize: 12 }
                Button { text: "Импортировать"; font.pixelSize: 11; onClicked: win.setAllDbChoice(1) }
                Button { text: "Не импортировать"; font.pixelSize: 11; onClicked: win.setAllDbChoice(0) }
                Button { text: "Заменить"; font.pixelSize: 11; onClicked: win.setAllDbChoice(2) }
                Item { Layout.fillWidth: true }
                Label { font.pixelSize: 11; color: root.muted
                    text: "Импортировать: " + win.dbChoiceCount(1) + " · Не импортировать: " + win.dbChoiceCount(0) + " · Заменить: " + win.dbChoiceCount(2) }
            }
            RowLayout {
                Layout.fillWidth: true; spacing: 6
                Label { text: "Код"; Layout.preferredWidth: 60; font.bold: true; font.pixelSize: 12 }
                Label { text: "Название"; Layout.fillWidth: true; font.bold: true; font.pixelSize: 12 }
                Label { text: "Ед."; Layout.preferredWidth: 60; font.bold: true; font.pixelSize: 12 }
                Label { text: "Импортировать"; Layout.preferredWidth: 110; horizontalAlignment: Text.AlignHCenter; font.bold: true; font.pixelSize: 12; wrapMode: Text.Wrap }
                Label { text: "Не импортировать"; Layout.preferredWidth: 110; horizontalAlignment: Text.AlignHCenter; font.bold: true; font.pixelSize: 12; wrapMode: Text.Wrap }
                Label { text: "Заменить"; Layout.preferredWidth: 110; horizontalAlignment: Text.AlignHCenter; font.bold: true; font.pixelSize: 12 }
            }
            ListView {
                id: dbview
                Layout.fillWidth: true; Layout.fillHeight: true
                clip: true; model: win.dbRows
                ScrollBar.vertical: ScrollBar {}
                delegate: RowLayout {
                    required property var modelData
                    required property int index
                    width: dbview.width; spacing: 6
                    Label { text: String(modelData.id); Layout.preferredWidth: 60; font.family: "Monospace" }
                    Label { text: modelData.name; Layout.fillWidth: true; elide: Text.ElideRight }
                    Label { text: modelData.unit || ""; Layout.preferredWidth: 60; color: root.muted }
                    Item {
                        Layout.preferredWidth: 110; Layout.preferredHeight: 34; Layout.fillHeight: true
                        CheckBox {
                            anchors.centerIn: parent
                            Binding on checked { value: win.dbChoice[index] === 1 }
                            onToggled: win.setDbChoice(index, 1)
                        }
                    }
                    Item {
                        Layout.preferredWidth: 110; Layout.preferredHeight: 34; Layout.fillHeight: true
                        CheckBox {
                            anchors.centerIn: parent
                            Binding on checked { value: win.dbChoice[index] === 0 }
                            onToggled: win.setDbChoice(index, 0)
                        }
                    }
                    Item {
                        Layout.preferredWidth: 110; Layout.preferredHeight: 34; Layout.fillHeight: true
                        CheckBox {
                            anchors.centerIn: parent
                            Binding on checked { value: win.dbChoice[index] === 2 }
                            onToggled: win.setDbChoice(index, 2)
                        }
                    }

                }
            }
            RowLayout {
                Layout.fillWidth: true
                Item { Layout.fillWidth: true }
                Button { text: "Отмена"; onClicked: dbSelectDialog.close() }
                Button { text: "Применить"; highlighted: true; onClicked: win.applyDbSelection() }
            }
        }
    }
    Dialog {
        id: dbNotFoundDialog
        title: "Импорт Sensors.DB"
        modal: true; width: 480
        anchors.centerIn: Overlay.overlay
        standardButtons: Dialog.Ok
        contentItem: Column {
            spacing: 8
            Text { width: 440; wrapMode: Text.Wrap; color: win.ink; font.pixelSize: 13
                  text: "Файл не найден, скопируйте Sensors.DB в папку с программой" }
            Text { width: 440; wrapMode: Text.WrapAnywhere; color: root.muted
                  font.pixelSize: 11; font.family: "Monospace"; text: chartManager.appDir() }
        }
    }
    Dialog {
        id: themeDialog
        title: "Оформление"
        modal: true; width: 520
        anchors.centerIn: Overlay.overlay
        header: Rectangle { implicitHeight: 42; color: root.chrome; radius: 8
            Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 8; color: root.ink }
            Text { anchors.centerIn: parent; text: themeDialog.title; color: "#FFFFFF"; font.pixelSize: 14; font.bold: true } }
        background: Rectangle { color: root.paper; border.color: root.line; radius: 8 }
        contentItem: ColumnLayout {
            spacing: 10
            RowLayout { spacing: 8
                Label { text: "Пресет:"; Layout.preferredWidth: 170 }
                ComboBox { id: presetCombo; Layout.preferredWidth: 260
                    model: ["Светлая (по умолчанию)", "Тёмная", "Пользовательская"]
                    onActivated: function(i) {
                        if (i === 0) { themeIni.chartBg = "#FFFFFF"; themeIni.gridColor = "#BBBBBB"; themeIni.colBorder = "#B9C4CE"
                                       themeIni.fg = "#12314E"; themeIni.muted = "#6B7A88"; themeIni.panel = "#F4F6F8"; themeIni.paper = "#FFFFFF"; themeIni.chrome = "#12314E" }
                        else if (i === 1) { themeIni.chartBg = "#161C22"; themeIni.gridColor = "#33404B"; themeIni.colBorder = "#46545F"
                                            themeIni.fg = "#E8EBEE"; themeIni.muted = "#9AA7B4"; themeIni.panel = "#20262C"; themeIni.paper = "#2A3138"; themeIni.chrome = "#0B0F13" }
                    }
                }
            }
            ColorField { label: "Фон колонок:"; value: themeIni.chartBg
                setter: function(c) { themeIni.chartBg = c; presetCombo.currentIndex = 2 } }
            ColorField { label: "Цвет линий сетки:"; value: themeIni.gridColor
                setter: function(c) { themeIni.gridColor = c; presetCombo.currentIndex = 2 } }
            ColorField { label: "Разделители колонок:"; value: themeIni.colBorder
                setter: function(c) { themeIni.colBorder = c; presetCombo.currentIndex = 2 } }
            ColorField { label: "Фон интерфейса:"; value: themeIni.panel
                setter: function(c) { themeIni.panel = c; presetCombo.currentIndex = 2 } }
            ColorField { label: "Поверхности (диалоги, поля):"; value: themeIni.paper
                setter: function(c) { themeIni.paper = c; presetCombo.currentIndex = 2 } }
            ColorField { label: "Меню и шапки диалогов:"; value: themeIni.chrome
                setter: function(c) { themeIni.chrome = c; presetCombo.currentIndex = 2 } }
            ColorField { label: "Основной текст:"; value: themeIni.fg
                setter: function(c) { themeIni.fg = c; presetCombo.currentIndex = 2 } }
            ColorField { label: "Второстепенный текст:"; value: themeIni.muted
                setter: function(c) { themeIni.muted = c; presetCombo.currentIndex = 2 } }
            RowLayout { spacing: 8
                Label { text: "Шрифт (пусто = системный):"; Layout.preferredWidth: 170 }
                TextField { id: tfFont; text: themeIni.uiFont; Layout.preferredWidth: 260
                    onEditingFinished: themeIni.uiFont = text.trim() }
            }
            Label { text: "Пример: Абвг 0123 ABC"; font.pixelSize: 14
                font.family: themeIni.uiFont }
        }
        footer: DialogButtonBox {
            Button { text: "Сбросить"; DialogButtonBox.buttonRole: DialogButtonBox.ActionRole
                onClicked: { themeIni.chartBg = "#FFFFFF"; themeIni.gridColor = "#BBBBBB"
                             themeIni.colBorder = "#B9C4CE"; themeIni.uiFont = ""
                             themeIni.fg = "#12314E"; themeIni.muted = "#6B7A88"
                             themeIni.panel = "#F4F6F8"; themeIni.paper = "#FFFFFF"; themeIni.chrome = "#12314E"
                             presetCombo.currentIndex = 0 } }
            Button { text: "Закрыть"; DialogButtonBox.buttonRole: DialogButtonBox.AcceptRole }
        }
    }

    Dialog {
        id: colorPickerDialog
        title: "Выбор цвета"
        modal: true; width: 320
        anchors.centerIn: Overlay.overlay
        property real pH: 0.0
        property real pS: 0.0
        property real pV: 1.0
        property var applyCb: null
        function hex2(n) { var s = n.toString(16); return s.length < 2 ? "0" + s : s }
        function hsvToRgb(h, s, v) {
            var c = v * s
            var hh = ((h % 360) + 360) % 360 / 60
            var x = c * (1 - Math.abs(hh % 2 - 1))
            var r = 0, g = 0, b = 0
            if (hh < 1) { r = c; g = x } else if (hh < 2) { r = x; g = c }
            else if (hh < 3) { g = c; b = x } else if (hh < 4) { g = x; b = c }
            else if (hh < 5) { r = x; b = c } else { r = c; b = x }
            var m = v - c
            return [Math.round((r + m) * 255), Math.round((g + m) * 255), Math.round((b + m) * 255)]
        }
        function currentHex() { var c = hsvToRgb(pH, pS, pV); return "#" + hex2(c[0]) + hex2(c[1]) + hex2(c[2]) }
        function rgbToHsv(r, g, b) {
            r /= 255; g /= 255; b /= 255
            var mx = Math.max(r, g, b), mn = Math.min(r, g, b), d = mx - mn
            var h = 0
            if (d > 0) {
                if (mx === r) h = 60 * (((g - b) / d) % 6)
                else if (mx === g) h = 60 * ((b - r) / d + 2)
                else h = 60 * ((r - g) / d + 4)
            }
            if (h < 0) h += 360
            return [h, (mx > 0 ? d / mx : 0), mx]
        }
        function openColor(hex, cb) {
            var h = String(hex)
            if (h.charAt(0) === "#") h = h.substring(1)
            if (h.length === 6) {
                var hsv = rgbToHsv(parseInt(h.substr(0, 2), 16), parseInt(h.substr(2, 2), 16), parseInt(h.substr(4, 2), 16))
                pH = hsv[0]; pS = hsv[1]; pV = hsv[2]
            }
            applyCb = cb
            open()
        }
        header: Rectangle { implicitHeight: 36; color: root.chrome; radius: 8
            Text { anchors.centerIn: parent; text: colorPickerDialog.title; color: "#FFFFFF"; font.pixelSize: 13; font.bold: true } }
        background: Rectangle { color: root.paper; border.color: root.line; radius: 8 }
        contentItem: ColumnLayout {
            spacing: 8
            Item {
                Layout.preferredWidth: 260; Layout.preferredHeight: 180
                Canvas {
                    id: svCanvas; width: 260; height: 180
                    onPaint: {
                        var ctx = getContext("2d")
                        var c = colorPickerDialog.hsvToRgb(colorPickerDialog.pH, 1, 1)
                        ctx.fillStyle = "#" + colorPickerDialog.hex2(c[0]) + colorPickerDialog.hex2(c[1]) + colorPickerDialog.hex2(c[2])
                        ctx.fillRect(0, 0, width, height)
                        var gw = ctx.createLinearGradient(0, 0, width, 0)
                        gw.addColorStop(0, "rgba(255,255,255,1)"); gw.addColorStop(1, "rgba(255,255,255,0)")
                        ctx.fillStyle = gw; ctx.fillRect(0, 0, width, height)
                        var gb = ctx.createLinearGradient(0, 0, 0, height)
                        gb.addColorStop(0, "rgba(0,0,0,0)"); gb.addColorStop(1, "rgba(0,0,0,1)")
                        ctx.fillStyle = gb; ctx.fillRect(0, 0, width, height)
                    }
                    Connections { target: colorPickerDialog; function onPHChanged() { svCanvas.requestPaint() } }
                }
                Rectangle {
                    x: colorPickerDialog.pS * 260 - 6; y: (1 - colorPickerDialog.pV) * 180 - 6
                    width: 12; height: 12; radius: 6
                    border.color: "#FFFFFF"; border.width: 2; color: "transparent"
                }
                MouseArea {
                    anchors.fill: parent
                    function grab(m) {
                        colorPickerDialog.pS = Math.max(0, Math.min(1, m.x / 260))
                        colorPickerDialog.pV = Math.max(0, Math.min(1, 1 - m.y / 180))
                    }
                    onPressed: grab(mouse)
                    onPositionChanged: if (pressed) grab(mouse)
                }
            }
            Item {
                Layout.preferredWidth: 260; Layout.preferredHeight: 18
                Canvas {
                    id: hueCanvas; width: 260; height: 18
                    onPaint: {
                        var ctx = getContext("2d")
                        var g = ctx.createLinearGradient(0, 0, width, 0)
                        var stops = ["#FF0000", "#FFFF00", "#00FF00", "#00FFFF", "#0000FF", "#FF00FF", "#FF0000"]
                        for (var i = 0; i < stops.length; ++i) g.addColorStop(i / 6, stops[i])
                        ctx.fillStyle = g; ctx.fillRect(0, 0, width, height)
                    }
                }
                Rectangle { x: colorPickerDialog.pH / 360 * 260 - 3; width: 6; height: 18
                    border.color: "#FFFFFF"; border.width: 1; color: "#88000000" }
                MouseArea {
                    anchors.fill: parent
                    function grab(m) { colorPickerDialog.pH = Math.max(0, Math.min(359.9, m.x / 260 * 360)) }
                    onPressed: grab(mouse)
                    onPositionChanged: if (pressed) grab(mouse)
                }
            }
            RowLayout { spacing: 8
                Label { text: "HTML:" }
                TextField {
                    id: hexTf; Layout.preferredWidth: 120
                    text: colorPickerDialog.currentHex()
                    onEditingFinished: {
                        var v = text.trim(); if (v.charAt(0) === "#") v = v.substring(1)
                        if (/^[0-9A-Fa-f]{6}$/.test(v)) {
                            var hsv = colorPickerDialog.rgbToHsv(parseInt(v.substr(0, 2), 16), parseInt(v.substr(2, 2), 16), parseInt(v.substr(4, 2), 16))
                            colorPickerDialog.pH = hsv[0]; colorPickerDialog.pS = hsv[1]; colorPickerDialog.pV = hsv[2]
                        } else { text = colorPickerDialog.currentHex() }
                    }
                }
                Rectangle { width: 46; height: 24; radius: 3; border.color: "#777"; color: colorPickerDialog.currentHex() }
            }
        }
        footer: DialogButtonBox {
            Button { text: "ОК"; DialogButtonBox.buttonRole: DialogButtonBox.AcceptRole
                onClicked: { if (colorPickerDialog.applyCb) colorPickerDialog.applyCb(colorPickerDialog.currentHex()); colorPickerDialog.close() } }
            Button { text: "Отмена"; DialogButtonBox.buttonRole: DialogButtonBox.RejectRole }
        }
    }

    SettingsDialog { id: settingsDialog }
    Dialog {
        id: helpDialog
        title: "Помощь"
        modal: true
        width: Math.min(root.width - 120, 820)
        height: Math.min(root.height - 120, 760)
        anchors.centerIn: Overlay.overlay
        closePolicy: Popup.CloseOnEscape
        header: Rectangle {
            implicitHeight: 46; color: root.chrome; radius: 8
            Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 8; color: root.chrome }
            Text { anchors.centerIn: parent; text: "Краткая помощь по программе MP-GeoSight"
                   color: "#FFFFFF"; font.pixelSize: 14; font.bold: true }
        }
        background: Rectangle { color: root.paper; border.color: root.line; radius: 8 }
        contentItem: Flickable {
            id: helpFlick
            clip: true
            contentWidth: width
            contentHeight: helpCol.implicitHeight + 28
            boundsBehavior: Flickable.StopAtBounds
            ScrollBar.vertical: ScrollBar {
                id: helpSb
                policy: ScrollBar.AlwaysOn
                width: 10
                contentItem: Rectangle {
                    implicitWidth: 8; radius: 4
                    color: helpSb.pressed ? root.accent : (helpSb.hovered ? root.inkSoft : root.muted)
                }
                background: Rectangle { radius: 4; color: root.panel }
            }
            Column {
                id: helpCol
                x: 18; y: 14
                width: helpFlick.width - 46
                spacing: 10
                HelpP { text: "Программа создавалась как альтернатива GeoSight от «ГЕРС» - так как компании давно не существует. А идейные продолжатели перешли на более новый софт с ключами. Я попытался создать более удобную программу, на мой взгляд для работы со станцией ГТИ Разрез-2.  Программа проверялась на ПК под Linux Kubuntu 64-bit, Windows 7\\10\\11 64-bit." }
                HelpH { text: "В «Меню»" }
                HelpSub { text: "«Настройки подключения»" }
                HelpP { text: "Виды меток на графиках «метка» или «линейка» - для просмотра данных в выбранных местах. Двойным кликом левой клавиши мышки создаем, если зажмем левую кнопку то можно перемещать по графику. Правой кнопкой закрываем." }
                HelpP { text: "IP - адрес удаленного ПК — вводим IP адресс ПК с GeoScape 1.6.17 (с другими не проверял)" }
                HelpP { text: "Датчики и шкалы в них по номерам датчиков из Sensors.DB" }
                HelpP { text: "<b>«Сохранить настройки отображения»</b> - сохраняется текущий набор колонок с параметрами" }
                HelpP { text: "<b>Обновить названия из «Sensors.csv»</b> - обновляет названия из файла Sensors.csv -это текстовый файл пример идет в комплекте шриф для совместимости между ОС в формате UTF-8" }
                HelpP { text: "Начиная с версии 0.2.5 появился встроенный редактор и возможность импорта из Sensors.DB" }
                HelpP { text: "<b>«Линейка или метка»</b> - с помощью этой функции вы выбираете как отображать данные на графиках. Если в виде меток то как обычно и в других программах, единственное отличие это что они закрываются «правой» кнопкой а открываются «левой» кнопкой мишки. Линейка показывает все данные по всем выведенным в колонках датчикам. Можно при зажатой правой кнопке перемещать «метки» и «линейки» по графикам." }
                HelpP { text: "<b>«Обновить названия из Sensors.csv»</b> - если вручную скопировали или отредактировали файл." }
                HelpP { text: "<b>«Расчет среднего значения»</b> - для этого зажмите кнопку shift и левую кнопку мышки и выделяете в колонке, в соседней колонке появится окно с расчетными данными. Также там будут отображаться максимальные значения для данного диапазона." }
                HelpP { text: "<b>«Оформление»</b> - настройка цветовых тем приложения." }
                HelpP { text: "<b>«Профили»</b> - позволяет сохранять и загружать ранее созданные ваши или чужие настройки колонок" }
                HelpP { text: "<b>Расчетные «Среднее» «Минимальное», «Максимальное»</b> - позволяет прямо в программе рассчитывать среднее, максимальное и минимальное значение при помощи кнопки shift и левой кнопки мыши в колонке с данными." }
                HelpP { text: "<b>«Линейки или метки»</b> - Выбор типа меток, в виде отдельных меток на графиках, или в виде «линий», тоже перемещаемых, позволяющих смотреть данный в один момент времени для всех отображаемых параметров." }
                HelpP { text: "<b>«Автоподключение при запуске»</b> - для автоматического подключения при запуске программы." }
                HelpP { text: "<b>«Live», «Архив»</b> - статусы возле IP адреса сервера позволяет сразу наблюдать архивные или текущие у вас данные на экране." }
            }
        }
        footer: DialogButtonBox {
            Button { text: "Закрыть"; DialogButtonBox.buttonRole: DialogButtonBox.RejectRole }
        }
    }
    AboutDialog { id: aboutDialog }
    TraceDialog { id: traceDialog }

    Dialog {
        id: colDialog
        property int col: 0
        title: "Колонка " + (col + 1)
        modal: true; width: 420
        anchors.centerIn: Overlay.overlay
        function openFor(i) {
            col = i
            cdLog.checked = chartManager.columnLog(i)
            cdMin.text = String(chartManager.columnMin(i))
            cdMax.text = String(chartManager.columnMax(i))
            open()
        }
        header: Rectangle { implicitHeight: 42; color: root.chrome; radius: 8
            Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 8; color: root.ink }
            Text { anchors.centerIn: parent; text: colDialog.title; color: "#FFFFFF"; font.pixelSize: 14; font.bold: true } }
            background: Rectangle { color: root.paper; border.color: root.line; radius: 8 }
            contentItem: ColumnLayout {
                spacing: 10
                CheckBox { id: cdLog; text: "Логарифмическая шкала" }
                RowLayout {
                    spacing: 8
                    Label { text: "Мин:"; color: root.ink; font.pixelSize: 12 }
                    TextField { id: cdMin; Layout.preferredWidth: 110; font.pixelSize: 13 }
                    Label { text: "Макс:"; color: root.ink; font.pixelSize: 12 }
                    TextField { id: cdMax; Layout.preferredWidth: 110; font.pixelSize: 13 }
                }
                Label { text: "Для лог-шкалы мин должен быть больше нуля."; color: root.muted; font.pixelSize: 11 }
            }
            footer: DialogButtonBox {
                Button { text: "Применить"; DialogButtonBox.buttonRole: DialogButtonBox.AcceptRole
                    onClicked: {
                        chartManager.setColumnLog(colDialog.col, cdLog.checked)
                        var lo = Number(cdMin.text), hi = Number(cdMax.text)
                        if (isFinite(lo) && isFinite(hi) && hi > lo && (!cdLog.checked || lo > 0))
                            chartManager.setColumnRange(colDialog.col, lo, hi)
                            chartManager.saveNow()
                            root.colRev++
                            colDialog.close()
                    } }
                    Button { text: "Отмена"; DialogButtonBox.buttonRole: DialogButtonBox.RejectRole }
            }
    }

    Dialog {
        id: colCloseConfirm
        title: "Удалить колонку"
        modal: true; width: 430
        anchors.centerIn: Overlay.overlay
        header: Rectangle { implicitHeight: 42; color: root.chrome; radius: 8
            Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 8; color: root.ink }
            Text { anchors.centerIn: parent; text: colCloseConfirm.title; color: "#FFFFFF"; font.pixelSize: 14; font.bold: true } }
            background: Rectangle { color: root.paper; border.color: root.line; radius: 8 }
            contentItem: Label { wrapMode: Text.Wrap; color: root.ink; font.pixelSize: 13
                text: "Удалить колонку " + (root.pendingRemoveCol + 1) + " вместе со всеми её параметрами?" }
                footer: DialogButtonBox {
                    Button { text: "Удалить"; DialogButtonBox.buttonRole: DialogButtonBox.AcceptRole
                        onClicked: { chartManager.removeColumn(root.pendingRemoveCol); root.colRev++; colCloseConfirm.close() } }
                        Button { text: "Отмена"; DialogButtonBox.buttonRole: DialogButtonBox.RejectRole }
                }
    }




    Dialog {
        id: libSave
        title: "Сохранить профиль (.cfg)"
        modal: true; width: 440
        anchors.centerIn: Overlay.overlay
        onAboutToShow: libName.text = "profile-" + Qt.formatDateTime(new Date(), "yyyyMMdd-hhmm") + ".cfg"
        header: Rectangle { implicitHeight: 42; color: root.chrome; radius: 8
            Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 8; color: root.ink }
            Text { anchors.centerIn: parent; text: libSave.title; color: "#FFFFFF"; font.pixelSize: 14; font.bold: true } }
            background: Rectangle { color: root.paper; border.color: root.line; radius: 8 }
            contentItem: ColumnLayout {
                spacing: 10
                Label { Layout.fillWidth: true; wrapMode: Text.Wrap; color: root.ink; font.pixelSize: 13
                    text: "Имя профиля:" }
                Label { Layout.fillWidth: true; wrapMode: Text.WrapAnywhere; color: root.muted; font.pixelSize: 11
                    font.family: "Monospace"; text: "Папка: " + chartManager.appDir() + "/profiles" }
                    TextField { id: libName; Layout.fillWidth: true; font.pixelSize: 14; font.family: "Monospace"; color: root.ink
                        background: Rectangle { radius: 6; color: libName.activeFocus ? Qt.lighter(root.accent, 1.85) : root.paper; border.color: libName.activeFocus ? root.accent : root.line } }
                        Label { Layout.fillWidth: true; wrapMode: Text.Wrap; color: root.muted; font.pixelSize: 11
                            text: "Файлы .cfg можно копировать на другие ПК и применять через «Путь к профилям» или через «Загрузить профиль колонок»." }
            }
            footer: DialogButtonBox {
                Button { text: "Сохранить"; DialogButtonBox.buttonRole: DialogButtonBox.AcceptRole
                    onClicked: {
                        var nm = libName.text.trim()
                        if (nm === "") { root.toast("Введите имя профиля"); return }
                        if (chartManager.saveToLibrary(nm)) { root.profilesRev++; root.toast("Профиль сохранён: " + nm); libSave.close() }
                        else root.toast("Ошибка: " + chartManager.lastError())
                    } }
                    Button { text: "Отмена"; DialogButtonBox.buttonRole: DialogButtonBox.RejectRole }
            }
    }

    Dialog {
        id: commentDialog
        property int col: 0
        property double t: 0
        property double yFrac: 0
        property int editId: -1
        title: editId >= 0 ? "Комментарий" : "Новый комментарий"
        modal: true; width: 420
        anchors.centerIn: Overlay.overlay
        header: Rectangle { implicitHeight: 42; color: root.chrome; radius: 8
            Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 8; color: root.ink }
            Text { anchors.centerIn: parent; text: commentDialog.title; color: "#FFFFFF"; font.pixelSize: 14; font.bold: true } }
            background: Rectangle { color: root.paper; border.color: root.line; radius: 8 }
            contentItem: TextArea {
                id: commentText
                wrapMode: TextArea.Wrap
                font.pixelSize: 13
                color: root.ink
                background: Rectangle { color: root.paper; border.color: root.line; radius: 6 }
            }
            footer: DialogButtonBox {
                Button { text: "Сохранить"; DialogButtonBox.buttonRole: DialogButtonBox.AcceptRole
                    onClicked: {
                        var txt = commentText.text.trim()
                        if (txt === "") { commentDialog.close(); return }
                        if (commentDialog.editId >= 0) chartManager.updateComment(commentDialog.col, commentDialog.editId, txt)
                            else chartManager.addComment(commentDialog.col, commentDialog.t, commentDialog.yFrac, txt)
                                commentDialog.close()
                    } }
                    Button { text: "Отмена"; DialogButtonBox.buttonRole: DialogButtonBox.RejectRole }
            }
    }

    Dialog {
        id: infoDialog
        property int idx: 0
        title: "Настройка информационного окна"
        modal: true; width: 520
        anchors.centerIn: Overlay.overlay
        function openFor(i) {
            idx = i
            var inf = chartManager.infos()[i]
            iTitle.text = inf.title; iSensor.value = inf.sensorId; iUnit.text = inf.unit; iDec.value = inf.decimals
            open()
        }
        header: Rectangle { implicitHeight: 42; color: root.chrome; radius: 8
            Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 8; color: root.ink }
            Text { anchors.centerIn: parent; text: infoDialog.title; color: "#FFFFFF"; font.pixelSize: 14; font.bold: true } }
            background: Rectangle { color: root.paper; border.color: root.line; radius: 8 }
            contentItem: ColumnLayout {
                spacing: 10
                Label { text: "Заголовок:"; color: root.ink; font.pixelSize: 12 }
                TextField { id: iTitle; Layout.fillWidth: true; font.pixelSize: 13 }
                RowLayout {
                    spacing: 10
                    Label { text: "Датчик:"; color: root.ink; font.pixelSize: 12 }
                    SpinBox { id: iSensor; from: 0; to: 65535; Layout.preferredWidth: 110 }
                    Label { text: "Единицы:"; color: root.ink; font.pixelSize: 12 }
                    TextField { id: iUnit; Layout.preferredWidth: 70; font.pixelSize: 13 }
                    Label { text: "Знаков:"; color: root.ink; font.pixelSize: 12 }
                    SpinBox { id: iDec; from: 0; to: 6; Layout.preferredWidth: 90 }
                }
                Label { text: "Датчик 0 = окно не выводит значение (—)."; color: root.muted; font.pixelSize: 11 }
            }
            footer: DialogButtonBox {
                Button { text: "Сохранить"; DialogButtonBox.buttonRole: DialogButtonBox.AcceptRole
                    onClicked: { chartManager.setInfo(infoDialog.idx, iSensor.value, iTitle.text, iUnit.text, iDec.value); infoDialog.close() } }
                    Button { text: "Отмена"; DialogButtonBox.buttonRole: DialogButtonBox.RejectRole }
            }
    }

    Dialog {
        id: pathLoad
        title: "Путь к профилям"
        modal: true; width: 560
        anchors.centerIn: Overlay.overlay
        onAboutToShow: loadPath.text = chartManager.appDir() + "/profiles/"
        header: Rectangle { implicitHeight: 42; color: root.chrome; radius: 8
            Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 8; color: root.ink }
            Text { anchors.centerIn: parent; text: pathLoad.title; color: "#FFFFFF"; font.pixelSize: 14; font.bold: true } }
        background: Rectangle { color: root.paper; border.color: root.line; radius: 8 }
        contentItem: ColumnLayout {
            spacing: 10
            Label { Layout.fillWidth: true; wrapMode: Text.Wrap; color: root.ink; font.pixelSize: 13
                text: "Полный путь к файлу .cfg:" }
            TextField { id: loadPath; Layout.fillWidth: true; font.pixelSize: 13; font.family: "Monospace"; color: root.ink
                background: Rectangle { radius: 6; color: loadPath.activeFocus ? Qt.lighter(root.accent, 1.85) : root.paper; border.color: loadPath.activeFocus ? root.accent : root.line } }
            Label { Layout.fillWidth: true; wrapMode: Text.Wrap; color: root.muted; font.pixelSize: 11
                text: "Профили из папки profiles также доступны в меню «Профили → Загрузить профиль колонок»." }
        }
        footer: DialogButtonBox {
            Button { text: "Применить"; DialogButtonBox.buttonRole: DialogButtonBox.AcceptRole
                onClicked: {
                    var pp = loadPath.text.trim()
                    if (pp === "") { root.toast("Укажите путь к файлу"); return }
                    if (chartManager.importFromFile(pp)) { root.profilesRev++; root.colRev++; root.toast("Профиль применён: " + pp); pathLoad.close() }
                    else root.toast("Ошибка: " + chartManager.lastError())
                } }
            Button { text: "Отмена"; DialogButtonBox.buttonRole: DialogButtonBox.RejectRole }
        }
    }
}
