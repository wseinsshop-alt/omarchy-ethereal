import QtQuick
import Quickshell.Io
import qs.Ui
import qs.Commons
BarWidget {
  id: root
  moduleName: "arch.vitals"
  implicitWidth: row.implicitWidth + 20
  implicitHeight: barSize
  property var stats: ["-", "-", "-", "-", "-"]
  readonly property bool live: !underFullscreen && !bar?.barHidden && !bar?.sessionLocked
  Timer { interval: 5000; running: root.live; triggeredOnStart: true; repeat: true; onTriggered: if (!sample.running) sample.running=true }
  Process {
    id: sample
    command: ["@@HOME@@/.local/bin/arch-vitals-sample"]
    stdout: SplitParser {
      onRead: function(line) {
        if (/^(-|[0-9.]{1,6}) (-|[0-9.]{1,6}) [0-9]{1,3} [0-9.]{1,6} [0-9.]{1,6}$/.test(line)) root.stats=line.split(" ")
      }
    }
  }
  Rectangle {
    anchors.fill: parent; anchors.margins: 2; radius: height/2
    color: "#cc101731"; border.color: "#655e699f"
  }
  Row {
    id: row
    anchors.centerIn: parent
    spacing: 9
    Repeater {
      model: ["CPU","GPU","RAM"]
      Row {
        required property int index
        required property string modelData
        spacing: 5
        Rectangle { visible: parent.index>0; width: 1; height: 11; anchors.verticalCenter: parent.verticalCenter; color: "#58657999" }
        Text {
          anchors.verticalCenter: parent.verticalCenter
          textFormat: Text.PlainText
          text: parent.modelData
          color: ["#aebaff","#ffc5aa","#96decf"][parent.index]
          font.family: root.bar?.fontFamily || Style.font.family
          font.pixelSize: 11; font.bold: true
        }
        Text {
          anchors.verticalCenter: parent.verticalCenter
          textFormat: Text.PlainText
          text: parent.index===2 ? root.stats[2]+"% · "+root.stats[3]+" ГиБ" : (root.stats[parent.index]==="-" ? "—" : Math.round(Number(root.stats[parent.index]))+"°C")
          color: "#fff1e5"
          font.family: root.bar?.fontFamily || Style.font.family
          font.pixelSize: 12
        }
      }
    }
  }
}
