import QtQuick
import Quickshell.Services.Mpris
import qs.Ui

BarWidget {
  id: host
  moduleName: "arch.melody"
  implicitHeight: barSize
  implicitWidth: player.item?.implicitWidth ?? 0
  visible: implicitWidth > 0
  Loader {
    id: player
    active: Mpris.players.values.length > 0
    anchors.fill: parent
    source: "PlayerView.qml"
    onLoaded: {
      item.bar = Qt.binding(() => host.bar)
      item.underFullscreen = Qt.binding(() => host.underFullscreen)
      item.settings = Qt.binding(() => host.settings)
    }
  }
}
