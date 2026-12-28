import QtQuick
import Quickshell.Io
import qs.Ui
import qs.Commons
import "Vitals.js" as Vitals

BarWidget {
  id: root
  moduleName: "arch.vitals"
  implicitWidth: row.implicitWidth + 22
  implicitHeight: barSize
  readonly property bool live: !underFullscreen && !bar?.barHidden && !bar?.sessionLocked
  property bool peaks: false
  property var history: []
  property double clockMs: Date.now()
  readonly property var values: Vitals.readings(history, peaks, clockMs)
  readonly property string typeface: bar?.fontFamily || Style.font.family
  readonly property string summary: (peaks ? "Пики за минуту. " : "Сейчас. ")
    + "CPU " + Vitals.label(values, 0) + ", GPU " + Vitals.label(values, 1)
    + ", RAM " + Vitals.label(values, 2) + ", " + Vitals.memory(values)
    + (values[4] === null ? "" : " из " + values[4].toFixed(1) + " ГиБ")

  function receive(line) {
    if (!live) return
    clockMs = Date.now()
    history = Vitals.record(history, line, clockMs)
  }

  onLiveChanged: if (!live) history = []
  Timer {
    interval: 5000; running: root.live; triggeredOnStart: true; repeat: true
    onTriggered: {
      root.clockMs = Date.now()
      if (!sample.running) sample.running = true
    }
  }
  Process {
    id: sample
    command: ["@@HOME@@/.local/bin/arch-vitals-sample"]
    stdout: SplitParser { onRead: function(line) { root.receive(line) } }
  }

  activeFocusOnTab: true
  Accessible.role: Accessible.Button
  Accessible.name: summary
  Accessible.description: peaks ? "Показать текущие значения" : "Показать пики за минуту"
  Accessible.onPressAction: peaks = !peaks
  Keys.onSpacePressed: peaks = !peaks
  Keys.onReturnPressed: peaks = !peaks
  Rectangle {
    anchors.fill: parent; anchors.margins: 2; radius: height / 2
    color: touch.containsMouse ? "#ed232e50" : "#d4101731"
    border.color: root.activeFocus ? "#f8e6d7" : root.peaks ? "#aa96decf" : "#705e699f"
  }
  Row {
    id: row
    anchors.centerIn: parent
    spacing: 9
    Repeater {
      model: ["CPU", "GPU", "RAM"]
      Row {
        id: metric
        required property int index
        required property string modelData
        readonly property color accent: ["#b8c5ff", "#ffc5aa", "#96decf"][index]
        spacing: 5
        Rectangle {
          visible: metric.index > 0
          width: 1; height: 11; anchors.verticalCenter: parent.verticalCenter
          color: "#68657999"
        }
        Text {
          anchors.verticalCenter: parent.verticalCenter
          textFormat: Text.PlainText
          text: metric.modelData
          color: metric.accent
          font.family: root.typeface
          font.pixelSize: 11; font.bold: true
        }
        Text {
          anchors.verticalCenter: parent.verticalCenter
          textFormat: Text.PlainText
          text: Vitals.label(root.values, metric.index)
          color: root.values[metric.index] === null ? "#9ba6c8" : "#fff3e9"
          font.family: root.typeface
          font.pixelSize: 12
        }
      }
    }
    Rectangle {
      anchors.verticalCenter: parent.verticalCenter
      height: 18
      width: Math.max(suffix.implicitWidth + 12, 61)
      radius: 8
      color: root.peaks ? "#3396decf" : "#201a9db7"
      Text {
        id: suffix
        anchors.centerIn: parent
        textFormat: Text.PlainText
        text: root.peaks ? "↑ 1 мин" : Vitals.memory(root.values)
        color: root.peaks ? "#baf6ea" : "#e2efff"
        font.family: root.typeface
        font.pixelSize: 11; font.bold: root.peaks
      }
      Rectangle {
        anchors.bottom: parent.bottom; anchors.horizontalCenter: parent.horizontalCenter
        width: parent.width - 16; height: 2; radius: 1
        color: "#50495674"
        visible: root.values[2] !== null
        Rectangle {
          width: parent.width * (root.values[2] || 0) / 100
          height: parent.height; radius: 1
          color: root.values[2] >= 90 ? "#ffb59e" : "#92e5d0"
        }
      }
    }
  }
  MouseArea {
    id: touch
    anchors.fill: parent
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    onClicked: root.peaks = !root.peaks
  }
}
