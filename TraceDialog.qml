import QtQuick 2.15
import QtQuick.Controls 2.15
import QtQuick.Layouts 1.15
import GeoSight 1.0

Dialog {
    id: dlg
    palette.window: dlg.win.panel
    palette.base: dlg.win.paper
    palette.button: dlg.win.paper
    palette.text: dlg.win.ink
    palette.windowText: dlg.win.ink
    palette.buttonText: dlg.win.ink
    palette.highlight: dlg.win.accent
    palette.highlightedText: "#FFFFFF"
    palette.mid: dlg.win.muted
    title: editMode ? "Параметр колонки" : "Новый параметр"
    modal: true
    width: 630
    height: 750
    anchors.centerIn: Overlay.overlay
    closePolicy: Popup.CloseOnEscape

    readonly property var win: ApplicationWindow.window

    property bool editMode: false
    property int colIndex: 0
    property int traceId: 0
    property int sensorId: 200
    property string titleStr: ""
    property string colorStr: "#0033CC"
    property string unitStr: ""
    property real minV: 0
    property real maxV: 100
    property bool alarmEnabled: false
    property real alarmMinV: 0
    property real alarmMaxV: 100
    property real lineWidthV: 1.2
    property int lineStyleV: 0
    property bool colLog: false
    property int tick: 0
    property var fullList: []
    property var shownList: []

    Timer { interval: 1000; running: dlg.visible; repeat: true; onTriggered: dlg.tick++ }

    function lum(hex) {
        var r = parseInt(hex.substr(1, 2), 16) / 255
        var g = parseInt(hex.substr(3, 2), 16) / 255
        var b = parseInt(hex.substr(5, 2), 16) / 255
        return 0.2126 * r + 0.7152 * g + 0.0722 * b
    }
    function fmtScale(v) {
        v = Number(v)
        if (!isFinite(v)) return ""
        if (colLog) {
            var s = v.toFixed(10)
            if (s.indexOf(".") >= 0) s = s.replace(/0+$/, "").replace(/\.$/, "")
            return s
        }
        return v.toFixed(1)
    }
    function refreshList() { fullList = sensorCatalog.csvSensors(); filterList() }
    function filterList() {
        var q = searchField.text.trim().toLowerCase()
        if (q === "") { shownList = fullList; return }
        var out = []
        for (var i = 0; i < fullList.length; ++i) {
            var s = fullList[i]
            if (String(s.id).indexOf(q) >= 0 || s.name.toLowerCase().indexOf(q) >= 0 ||
                String(s.unit || "").toLowerCase().indexOf(q) >= 0) out.push(s)
        }
        shownList = out
    }
    function setSensor(id) {
        sensorId = id
        unitStr = sensorCatalog.displayUnit(id)
        titleStr = sensorCatalog.displayName(id)
        minV = sensorCatalog.displayMin(id)
        maxV = sensorCatalog.displayMax(id)
        titleField.text = titleStr
        if (!dlg.colLog) { minField.text = dlg.fmtScale(minV); maxField.text = dlg.fmtScale(maxV) }
    }
    function decadeRange() {
        var ts = chartManager.tracesOf(dlg.colIndex)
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
    function syncColLog() {
        colLog = chartManager.columnLog(dlg.colIndex)
        if (colLog) {
            minField.text = dlg.fmtScale(chartManager.columnMin(dlg.colIndex))
            maxField.text = dlg.fmtScale(chartManager.columnMax(dlg.colIndex))
        }
    }
    function rangeEdited() {
        if (!colLog) return
        var mn = parseFloat(minField.text), mx = parseFloat(maxField.text)
        if (isNaN(mn) || isNaN(mx)) return
        chartManager.setColumnRange(dlg.colIndex, mn, mx)
    }
    function openAdd(col) {
        editMode = false; colIndex = col; traceId = 0
        searchField.text = ""
        refreshList()
        colorStr = "#0033CC"
          alarmEnabled = false
          alarmMinV = 0
          alarmMaxV = 100
          lineWidthV = 1.2
          lineStyleV = 0
        setSensor(fullList.length ? fullList[0].id : 200)
        syncColLog()
        open()
    }
    function openEdit(col, t) {
        editMode = true; colIndex = col; traceId = t.id
        searchField.text = ""
        refreshList()
        sensorId = t.sensorId
        unitStr = sensorCatalog.displayUnit(t.sensorId)
        titleStr = t.title; colorStr = t.color; minV = t.min; maxV = t.max
          alarmEnabled = t.alarmEnabled === true
          alarmMinV = Math.round((t.alarmMin || 0) * 100) / 100
          alarmMaxV = Math.round((t.alarmMax || 100) * 100) / 100
          lineWidthV = t.lineWidth || 1.2
          lineStyleV = t.lineStyle || 0
          widthSpin.value = Math.round(lineWidthV * 10)
          styleCombo.currentIndex = lineStyleV
        titleField.text = t.title; minField.text = dlg.fmtScale(t.min); maxField.text = dlg.fmtScale(t.max)
          alarmCheck.checked = alarmEnabled
          alarmMinField.text = alarmMinV.toFixed(2)
          alarmMaxField.text = alarmMaxV.toFixed(2)
        syncColLog()
        open()
    }
    function apply() {
        var mn = parseFloat(minField.text), mx = parseFloat(maxField.text)
        if (isNaN(mn)) mn = 0
        if (isNaN(mx) || mx <= mn) mx = mn + 1
        if (!colLog) { mn = Math.round(mn * 10) / 10; mx = Math.round(mx * 10) / 10 }
        var ttl = titleField.text.trim()
        if (ttl === "") ttl = sensorCatalog.displayName(dlg.sensorId)
        if (colLog) chartManager.setColumnRange(colIndex, mn, mx)
        if (editMode) chartManager.updateTrace(colIndex, traceId, sensorId, ttl, colorStr, mn, mx)
        else chartManager.addTrace(colIndex, sensorId, ttl, colorStr, mn, mx)

          // Сохраняем настройки сигнализации через метод C++
          if (traceId > 0) {
              chartManager.setTraceAlarm(colIndex, traceId, alarmEnabled, alarmMinV, alarmMaxV)
          } else {
              // Для нового параметра — находим последний добавленный
              var traces = chartManager.tracesOf(colIndex)
              if (traces.length > 0) {
                  var lastId = traces[traces.length - 1].id
                  chartManager.setTraceAlarm(colIndex, lastId, alarmEnabled, alarmMinV, alarmMaxV)
              }
          }
        var _lid = traceId
        if (_lid === 0) { var _ts = chartManager.tracesOf(colIndex); if (_ts.length) _lid = _ts[_ts.length-1].id }
        if (_lid > 0) chartManager.setTraceLine(colIndex, _lid, lineWidthV, lineStyleV)
        win.toast(editMode ? "Параметр обновлён" : "Параметр добавлен в колонку " + (colIndex + 1))
        close()
    }

    header: Rectangle {
        implicitHeight: 48
        color: dlg.win.chrome
        radius: 8
        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 8; color: dlg.win.chrome }
        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 16; anchors.rightMargin: 16
            Text { text: dlg.title; color: "#FFFFFF"; font.pixelSize: 16; font.bold: true }
            Item { Layout.fillWidth: true }
            Text { text: "колонка " + (dlg.colIndex + 1); color: "#9FB6CC"; font.pixelSize: 12 }
        }
    }
    background: Rectangle { color: dlg.win.paper; border.color: dlg.win.line; radius: 8 }

    contentItem: Flickable {
        clip: true
        contentHeight: dlgCol.implicitHeight + 24
        flickableDirection: Flickable.VerticalFlick
        ScrollBar.vertical: ScrollBar {
            policy: ScrollBar.AsNeeded
            background: Rectangle { color: Qt.darker(dlg.win.paper, 1.25); radius: 4 }
            contentItem: Rectangle { implicitWidth: 8; radius: 4; color: dlg.win.inkSoft }
        }
        ColumnLayout {
            id: dlgCol
            width: parent.width
            spacing: 10

            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                Label { text: "Датчик:"; color: dlg.win.ink; font.pixelSize: 13; font.bold: true }
                TextField {
                    id: searchField
                    Layout.fillWidth: true
                    placeholderText: "Поиск по коду, названию или единицам…"
                    font.pixelSize: 13
                    color: dlg.win.ink
                    onTextChanged: dlg.filterList()
                    background: Rectangle { radius: 6; color: searchField.activeFocus ? Qt.lighter(dlg.win.accent, 1.85) : dlg.win.paper
                                            border.color: searchField.activeFocus ? dlg.win.accent : dlg.win.line }
                }
                Label { text: dlg.shownList.length + " / " + dlg.fullList.length; color: dlg.win.muted; font.pixelSize: 11 }
                Button { text: "Перечитать CSV"; font.pixelSize: 11
                    onClicked: { if (sensorCatalog.reloadCsv()) { dlg.refreshList(); dlg.win.toast("Sensors.csv перечитан") }
                                 else dlg.win.toast("Sensors.csv не найден") } }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 150
                radius: 6
                color: dlg.win.paper
                border.color: dlg.win.line
                Text {
                    anchors.centerIn: parent; width: parent.width - 50
                    visible: dlg.fullList.length === 0
                    horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap
                    color: dlg.win.muted; font.pixelSize: 12
                    text: "Sensors.csv не загружен. Положите файл рядом с программой и нажмите «Перечитать CSV», либо задайте код вручную."
                }
                ListView {
                    id: sensorView
                    anchors.fill: parent; anchors.margins: 4
                    clip: true
                    model: dlg.shownList
                    delegate: Rectangle {
                        required property var modelData
                        width: sensorView.width; height: 30; radius: 5
                        color: ma.hovered ? Qt.lighter(dlg.win.paper, 1.15) : (dlg.sensorId === modelData.id ? dlg.win.panel : "transparent")
                        border.color: dlg.sensorId === modelData.id ? dlg.win.accent : "transparent"
                        RowLayout {
                            anchors.fill: parent; anchors.leftMargin: 6; anchors.rightMargin: 8; spacing: 8
                            Rectangle {
                                Layout.preferredWidth: 46; Layout.preferredHeight: 20; radius: 4
                                color: dlg.sensorId === modelData.id ? dlg.win.accent : Qt.lighter(dlg.win.paper, 1.2)
                                Text { anchors.centerIn: parent; text: modelData.id; font.pixelSize: 11; font.bold: true
                                       font.family: "Monospace"; color: dlg.sensorId === modelData.id ? "#FFFFFF" : dlg.win.ink }
                            }
                            Text { Layout.fillWidth: true; text: modelData.name; color: dlg.win.ink; font.pixelSize: 12
                                   font.bold: dlg.sensorId === modelData.id; elide: Text.ElideRight }
                            Text { text: modelData.unit || ""; color: dlg.win.muted; font.pixelSize: 11 }
                            Text { text: (dlg.tick, Number(dataStore.value(modelData.id)).toFixed(2)); color: dlg.win.inkSoft
                                   font.pixelSize: 11; font.family: "Monospace" }
                        }
                        MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; onClicked: dlg.setSensor(modelData.id) }
                    }
                    ScrollBar.vertical: ScrollBar {
                        policy: ScrollBar.AsNeeded
                        background: Rectangle { color: Qt.darker(dlg.win.paper, 1.25); radius: 4 }
                        contentItem: Rectangle { implicitWidth: 8; radius: 4; color: dlg.win.inkSoft }
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                Label { text: "Код:"; color: dlg.win.ink; font.pixelSize: 13; font.bold: true }
                SpinBox { from: 1; to: 65535; value: dlg.sensorId; onValueModified: dlg.setSensor(value); Layout.preferredWidth: 110 }
                Label { text: "Название:"; color: dlg.win.ink; font.pixelSize: 13; font.bold: true }
                TextField {
                    id: titleField
                    Layout.fillWidth: true
                    font.pixelSize: 13; color: dlg.win.ink
                    onTextChanged: dlg.titleStr = text
                    background: Rectangle { radius: 6; color: titleField.activeFocus ? Qt.lighter(dlg.win.accent, 1.85) : dlg.win.paper
                                            border.color: titleField.activeFocus ? dlg.win.accent : dlg.win.line }
                }
                Button { text: "Из каталога"; font.pixelSize: 11; onClicked: dlg.setSensor(dlg.sensorId) }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                Label { text: "Цвет:"; color: dlg.win.ink; font.pixelSize: 13; font.bold: true }
                Flow {
                    Layout.fillWidth: true
                    spacing: 6
                    Repeater {
                        model: ["#D40000", "#0033CC", "#00A651", "#E6007E", "#E8720C", "#00A3E8",
                                "#8A2BE2", "#00B8A9", "#C2185B", "#6B7A88", "#111111", "#FF7A00"]
                        Rectangle {
                            required property var modelData
                            width: 26; height: 26; radius: 6
                            color: modelData
                            border.color: dlg.colorStr === modelData ? dlg.win.ink : dlg.win.line
                            border.width: dlg.colorStr === modelData ? 2 : 1
                            Text { anchors.centerIn: parent; visible: dlg.colorStr === modelData; text: "✓"
                                   font.pixelSize: 13; font.bold: true; color: dlg.lum(modelData) > 0.55 ? "#12314E" : "#FFFFFF" }
                            MouseArea { anchors.fill: parent; hoverEnabled: true; onClicked: dlg.colorStr = modelData
                                        cursorShape: Qt.PointingHandCursor }
                        }
                    }
                }
                Rectangle { Layout.preferredWidth: 46; Layout.preferredHeight: 26; radius: 6
                            color: dlg.colorStr; border.color: dlg.win.line }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                Label { text: "Масштаб колонки:"; color: dlg.win.ink; font.pixelSize: 13; font.bold: true }
                ComboBox {
                    id: scaleCombo
                    Layout.preferredWidth: 170
                    model: ["Линейный", "Логарифмический"]
                    currentIndex: dlg.colLog ? 1 : 0
                    font.pixelSize: 12
                    onActivated: function(i) {
                        var log = (i === 1)
                        dlg.colLog = log
                        chartManager.setColumnLog(dlg.colIndex, log)
                        if (log) {
                            var r = dlg.decadeRange()
                            chartManager.setColumnRange(dlg.colIndex, r[0], r[1])
                            minField.text = dlg.fmtScale(r[0]); maxField.text = dlg.fmtScale(r[1])
                        } else {
                            minField.text = dlg.fmtScale(dlg.minV); maxField.text = dlg.fmtScale(dlg.maxV)
                        }
                    }
                    background: Rectangle { radius: 6; color: dlg.win.paper; border.color: scaleCombo.hovered ? dlg.win.accent : dlg.win.line }
                }
                Label {
                    visible: dlg.colLog
                    text: "лог: единый мин/макс для всех датчиков колонки"
                    color: dlg.win.muted; font.pixelSize: 11
                }
                Item { Layout.fillWidth: true }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                Label { text: "Мин:"; color: dlg.win.ink; font.pixelSize: 13; font.bold: true }
                TextField {
                    id: minField
                    Layout.preferredWidth: 90
                    font.pixelSize: 13; font.family: "Monospace"; color: dlg.win.ink
                    validator: DoubleValidator { notation: DoubleValidator.StandardNotation }
                    onEditingFinished: dlg.rangeEdited()
                    background: Rectangle { radius: 6; color: minField.activeFocus ? Qt.lighter(dlg.win.accent, 1.85) : dlg.win.paper
                                            border.color: minField.activeFocus ? dlg.win.accent : dlg.win.line }
                }
                Label { text: "Макс:"; color: dlg.win.ink; font.pixelSize: 13; font.bold: true }
                TextField {
                    id: maxField
                    Layout.preferredWidth: 90
                    font.pixelSize: 13; font.family: "Monospace"; color: dlg.win.ink
                    validator: DoubleValidator { notation: DoubleValidator.StandardNotation }
                    onEditingFinished: dlg.rangeEdited()
                    background: Rectangle { radius: 6; color: maxField.activeFocus ? Qt.lighter(dlg.win.accent, 1.85) : dlg.win.paper
                                            border.color: maxField.activeFocus ? dlg.win.accent : dlg.win.line }
                }
                Label { text: dlg.unitStr; color: dlg.win.muted; font.pixelSize: 12 }
                Button { text: "По данным"; font.pixelSize: 11
                    onClicked: {
                        if (dlg.colLog) {
                            var dr = dlg.decadeRange()
                            chartManager.setColumnRange(dlg.colIndex, dr[0], dr[1])
                            minField.text = dlg.fmtScale(dr[0]); maxField.text = dlg.fmtScale(dr[1])
                        } else {
                            var r = dataStore.rangeOf(dlg.sensorId)
                            minField.text = dlg.fmtScale(Number(r[0]).toFixed(2)); maxField.text = dlg.fmtScale(Number(r[1]).toFixed(2))
                        }
                    } }
                Item { Layout.fillWidth: true }
                Label { text: "Колонка:"; color: dlg.win.ink; font.pixelSize: 13; font.bold: true }
                ComboBox {
                    id: colCombo
                    Layout.preferredWidth: 120
                    displayText: "Колонка " + (colCombo.currentIndex + 1)
                    model: chartManager.rowCount()
                    currentIndex: dlg.colIndex
                    onActivated: function(i) { dlg.colIndex = i; dlg.syncColLog() }
                    delegate: ItemDelegate {
                        required property int index
                        width: colCombo.width
                        text: "Колонка " + (index + 1)
                        font.pixelSize: 12
                        highlighted: colCombo.highlightedIndex === index
                    }
                    background: Rectangle { radius: 6; color: dlg.win.paper; border.color: colCombo.hovered ? dlg.win.accent : dlg.win.line }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                Label { text: "Толщина линии:"; color: dlg.win.ink; font.pixelSize: 13; font.bold: true }
                SpinBox {
                    id: widthSpin
                    from: 2; to: 80; stepSize: 1
                    value: Math.round(dlg.lineWidthV * 10)
                    onValueModified: dlg.lineWidthV = value / 10
                    textFromValue: function(v) { return (v / 10).toFixed(1) }
                    Layout.preferredWidth: 110
                }
                Label { text: "Тип линии:"; color: dlg.win.ink; font.pixelSize: 13; font.bold: true }
                ComboBox {
                    id: styleCombo
                    Layout.preferredWidth: 170
                    model: ["Сплошная", "Пунктир", "Тире-точка"]
                    currentIndex: dlg.lineStyleV
                    onActivated: function(i) { dlg.lineStyleV = i }
                    font.pixelSize: 12
                }
                Item { Layout.fillWidth: true }
            }

            // === Сигнализация ===
            RowLayout {
    Layout.fillWidth: true
    spacing: 6
    CheckBox { id: alarmCheck; text: "Сигнализация"; checked: dlg.alarmEnabled; onCheckedChanged: dlg.alarmEnabled = checked }
    Label { text: "Мин:"; color: dlg.win.ink; font.pixelSize: 12 }
    TextField {
        id: alarmMinField
        Layout.preferredWidth: 90
        font.pixelSize: 12; font.family: "Monospace"; color: dlg.win.ink
        validator: DoubleValidator { decimals: 2; notation: DoubleValidator.StandardNotation; locale: "C" }
        onEditingFinished: { dlg.alarmMinV = Math.round((parseFloat(text.replace(",", ".")) || 0) * 100) / 100; text = dlg.alarmMinV.toFixed(2) }
        background: Rectangle { radius: 6; color: alarmMinField.activeFocus ? Qt.lighter(dlg.win.accent, 1.85) : dlg.win.paper
                                border.color: alarmMinField.activeFocus ? dlg.win.accent : dlg.win.line }
    }
    Button { text: "−"; Layout.preferredWidth: 28; onClicked: { dlg.alarmMinV = Math.round((dlg.alarmMinV - 0.01) * 100) / 100; alarmMinField.text = dlg.alarmMinV.toFixed(2) } }
    Button { text: "+"; Layout.preferredWidth: 28; onClicked: { dlg.alarmMinV = Math.round((dlg.alarmMinV + 0.01) * 100) / 100; alarmMinField.text = dlg.alarmMinV.toFixed(2) } }
    Label { text: "Макс:"; color: dlg.win.ink; font.pixelSize: 12 }
    TextField {
        id: alarmMaxField
        Layout.preferredWidth: 90
        font.pixelSize: 12; font.family: "Monospace"; color: dlg.win.ink
        validator: DoubleValidator { decimals: 2; notation: DoubleValidator.StandardNotation; locale: "C" }
        onEditingFinished: { dlg.alarmMaxV = Math.round((parseFloat(text.replace(",", ".")) || 100) * 100) / 100; text = dlg.alarmMaxV.toFixed(2) }
        background: Rectangle { radius: 6; color: alarmMaxField.activeFocus ? Qt.lighter(dlg.win.accent, 1.85) : dlg.win.paper
                                border.color: alarmMaxField.activeFocus ? dlg.win.accent : dlg.win.line }
    }
    Button { text: "−"; Layout.preferredWidth: 28; onClicked: { dlg.alarmMaxV = Math.round((dlg.alarmMaxV - 0.01) * 100) / 100; alarmMaxField.text = dlg.alarmMaxV.toFixed(2) } }
    Button { text: "+"; Layout.preferredWidth: 28; onClicked: { dlg.alarmMaxV = Math.round((dlg.alarmMaxV + 0.01) * 100) / 100; alarmMaxField.text = dlg.alarmMaxV.toFixed(2) } }
    Label { text: dlg.unitStr; color: dlg.win.muted; font.pixelSize: 12 }
    Item { Layout.fillWidth: true }
}

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 120
                radius: 6
                color: dlg.win.paper
                border.color: dlg.win.line
                ColumnLayout {
                    anchors.fill: parent; anchors.margins: 6; spacing: 4
                    Label { text: "Предпросмотр · окно " + (chartManager.timeWindow / 60).toFixed(0) + " мин"
                            color: dlg.win.muted; font.pixelSize: 10 }
                    GeoChart {
                    bgColor: dlg.win.paper
                    gridColor: dlg.win.line
                    fontFamily: dlg.win.font.family
                        Layout.fillWidth: true; Layout.fillHeight: true
                        store: dataStore
                        windowSeconds: chartManager.timeWindow
                        offsetSeconds: chartManager.viewOffset
                        logScale: dlg.colLog
                        sharedMin: parseFloat(minField.text) || 0.0001
                        sharedMax: parseFloat(maxField.text) || 10
                        traces: [{ sensorId: dlg.sensorId, title: dlg.titleStr, color: dlg.colorStr,
                                   min: parseFloat(minField.text) || 0, max: parseFloat(maxField.text) || 100,
                                   lineWidth: dlg.lineWidthV, lineStyle: dlg.lineStyleV }]
                    }
                }
            }
        }
    }

    footer: DialogButtonBox {
        padding: 10
        Button {
            text: "Удалить параметр из колонки"
            visible: dlg.editMode
            DialogButtonBox.buttonRole: DialogButtonBox.DestructiveRole
            font.pixelSize: 12
            contentItem: Text { text: parent.text; color: dlg.win.bad; font: parent.font
                                horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
            background: Rectangle { radius: 6; implicitHeight: 34
                                    color: parent.down ? "#FBE9E9" : "#FFFFFF"; border.color: dlg.win.bad }
            onClicked: {
                chartManager.removeTrace(dlg.colIndex, dlg.traceId)
                dlg.win.toast("Параметр удалён из колонки")
                dlg.close()
            }
        }
        Item { Layout.fillWidth: true }
        Button { text: "Отмена"; DialogButtonBox.buttonRole: DialogButtonBox.RejectRole; font.pixelSize: 13 }
        Button {
            text: dlg.editMode ? "Сохранить" : "Добавить"
            DialogButtonBox.buttonRole: DialogButtonBox.AcceptRole
            font.pixelSize: 13; font.bold: true
            contentItem: Text { text: parent.text; color: dlg.win.paper; font: parent.font
                                horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
            background: Rectangle { radius: 6; implicitHeight: 34; implicitWidth: 130
                                    color: parent.down ? dlg.win.ink : dlg.win.inkSoft }
            onClicked: dlg.apply()
        }
    }
}
