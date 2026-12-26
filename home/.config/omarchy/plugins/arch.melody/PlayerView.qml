import Quickshell.Io
import Quickshell.Services.Pipewire
import QtQuick
import Quickshell.Services.Mpris
import qs.Ui
import qs.Commons
import qs.Commons as Commons
import "MediaKind.js" as MediaKind

BarWidget {
  id: root
  moduleName: "arch.melody"
  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }
  property var chosen: null
  property bool flipMode: false
  readonly property string itemKey: JSON.stringify([sourceId, title, artist, String(activePlayer?.metadata?.["xesam:url"] || "").slice(0,4096)])
  onItemKeyChanged: { flipMode = false; elapsed = 0 }
  readonly property bool video: MediaKind.isVideo(activePlayer) !== flipMode
  readonly property string mediaLabel: strings.t(video ? "video" : "music")
  readonly property var sourcePlayers: Mpris.players.values.filter(p => {
    if (!p || !(p.trackTitle || p.trackArtist)) return false
    return !!p.trackArtist || !/^Яндекс Музыка(?:$|\s+[—–-])/i.test(String(p.trackTitle).trim())
  })
  readonly property var activePlayer: sourcePlayers.includes(chosen) && (chosen.isPlaying || popupOpen || !sourcePlayers.some(p => p.isPlaying)) ? chosen : (sourcePlayers.find(p => p.isPlaying) || sourcePlayers[0] || null)
  readonly property bool isPlaying: !!activePlayer && activePlayer.isPlaying
  property string title: String(activePlayer?.trackTitle || "").slice(0,200)
  property string artist: String(activePlayer?.trackArtist || "").slice(0,140)
  property bool popupOpen: false
  readonly property bool acceptsUnderFullscreen: true
  function close() { popupOpen = false }
  onActivePlayerChanged: { if (!activePlayer) close(); Qt.callLater(rememberPlayback) }
  function control(action) {
    const p = activePlayer
    if (!p) return
    if ((action === "back10" || action === "forward10") && p.canSeek) {
      p.position = Math.min(root.seconds,Math.max(0,p.position+(action==="back10" ? -10 : 10)))
      return
    }
    if (action === "previous" && p.canGoPrevious) p.previous()
    if (action === "next" && p.canGoNext) p.next()
    if (action === "playPause") {
      if (p.canTogglePlaying) p.togglePlaying()
      else if (p.isPlaying && p.canPause) p.pause()
      else if (p.canPlay) p.play()
    }
  }
  readonly property string sourceId: String(activePlayer?.dbusName || "")
  readonly property string appName: String(activePlayer?.identity || "").toLowerCase().replace(/[^a-zа-я0-9]/g, "")
  readonly property bool yandex: /yandexmusic|яндексмузыка/.test(appName)
  readonly property var streams: Pipewire.nodes.values.filter(n => n && n.isStream && (n.isSink || String(n.type).includes("Stream/Output/Audio")))
  PwObjectTracker { objects: root.streams }
  function matches(n) {
    if (!activePlayer || !n.ready || !n.audio) return false
    const props = n.properties || {}
    const names = [props["application.process.binary"], props["application.name"], n.name, props["application.id"]]
      .map(x => String(x || "").toLowerCase().replace(/[^a-zа-я0-9]/g,""))
    if (yandex) return names.some(x=>x.includes("yandexmusic") || x.includes("яндексмузыка"))
    const entry = String(activePlayer.desktopEntry || "").toLowerCase().replace(/[^a-z0-9]/g,"")
    return names.some(x => x && (x===appName || x===entry || (x==="firefox" && appName.includes("firefox"))))
  }
  readonly property var channels: streams.filter(n=>matches(n))
  readonly property var audio: channels.length ? channels[0].audio : null
  readonly property real maxLevel: 1.5
  property var saved: ({})
  readonly property real level: audio ? (audio.muted ? 0 : Math.min(maxLevel, audio.volume)) : (saved[sourceId]?.level ?? 1)

  function rememberLevel(value, pending) {
    const previous = saved[sourceId]
    if (previous?.level === value && previous.pending === pending) return
    const copy = Object.assign({}, saved)
    copy[sourceId] = {
      level: value, pending: pending,
      lastLevel: value > 0 ? value : (previous?.lastLevel ?? .55)
    }
    saved = copy
  }

  function setLevel(v) {
    if (!sourceId) return
    const target = Math.max(0, Math.min(maxLevel, v))
    rememberLevel(target, !audio)
    for (const n of channels) {
      if (!n?.audio) continue
      n.audio.volume=target
      if (target>0 && n.audio.muted) n.audio.muted=false
    }
  }
  function toggleMute() {
    setLevel(level > 0 ? 0 : (audio?.volume || saved[sourceId]?.lastLevel || .55))
  }

  // Opening the mixer adds a peak monitor, changing the node list even when
  // playback is unchanged. Only write back an edit made while the stream was absent.
  onChannelsChanged: Qt.callLater(syncLevel)
  onLevelChanged: if (audio) Qt.callLater(syncLevel)
  function syncLevel() {
    if (!audio || !sourceId) return
    const cached = saved[sourceId]
    if (cached?.pending) setLevel(cached.level)
    else rememberLevel(level, false)
  }
  readonly property string cover: String(activePlayer?.trackArtUrl || "").slice(0,2048)
  readonly property string artwork: /^file:\/\//.test(cover) ? cover : ""
  property var levels: []
  property bool soundChecked: false
  readonly property bool moving: !video && isPlaying && !!bar && !bar.barHidden && !bar.sessionLocked && !underFullscreen && !Style.reduceMotion
  readonly property color peach: video ? "#ffc5a4" : "#ffce91"
  readonly property color iris: video ? "#a3c4ff" : "#73ead5"
  property real phase: 0
  SequentialAnimation on phase {
    running: root.moving && root.popupOpen
    loops: Animation.Infinite
    NumberAnimation { from: 0; to: 1; duration: Style.duration(3100); easing.type: Easing.InOutSine }
    NumberAnimation { from: 1; to: 0; duration: Style.duration(3100); easing.type: Easing.InOutSine }
  }
  Process {
    id: spectrum
    command: ["@@HOME@@/.local/bin/arch-melody-spectrum"]
    running: root.moving
    stdout: SplitParser {
      onRead: function(line) {
        if (line.length > 55 || !/^\[(\d{1,3},){11}\d{1,3}\]$/.test(line)) return
        root.levels = JSON.parse(line)
        if (!root.soundChecked && root.levels.some(v => v > 5)) { root.soundChecked = true; console.log("Melody: audio levels verified") }
      }
    }
    onExited: root.levels = []
  }
  component Waves: Row {
    property int bars: 12
    property real gap: 2
    property real amplitude: 15
    spacing: gap
    height: amplitude
    Repeater {
      model: parent.bars
      Rectangle {
        required property int index
        readonly property real fraction: index / (parent.bars - 1)
        readonly property int band: parent.bars === 12 ? index : Math.round(Math.abs(fraction * 2 - 1) * 11)
        width: (parent.width - (parent.bars-1)*parent.gap) / parent.bars
        anchors.verticalCenter: parent.verticalCenter
        height: 2 + (parent.amplitude - 2) * (root.moving ? Math.min(1,(root.levels[band] || 0)/86) : 0.13)
        radius: width/2
        color: Qt.tint(root.iris,Qt.alpha(root.peach,0.5+0.5*Math.sin(fraction*4.2 + root.phase*3.14)))
        Behavior on height { NumberAnimation { duration: Style.duration(64); easing.type: Easing.OutQuad } }
      }
    }
  }
  implicitHeight: barSize
  property var playedPlayer: null
  function rememberPlayback() {
    if (isPlaying) playedPlayer = activePlayer
    else if (!activePlayer) playedPlayer = null
  }
  onIsPlayingChanged: rememberPlayback()
  Component.onCompleted: rememberPlayback()
  readonly property bool showMedia: !!activePlayer && (isPlaying || playedPlayer === activePlayer || yandex || ((video || flipMode) && activePlayer.playbackState === MprisPlaybackState.Paused))
  visible: showMedia
  implicitWidth: showMedia ? row.implicitWidth + Style.space(26) : 0
  Rectangle {
    anchors.fill: parent
    anchors.margins: Style.space(2)
    radius: height / 2
    gradient: Gradient {
      orientation: Gradient.Horizontal
      GradientStop { position: 0; color: "#f3101f28" }
      GradientStop { position: 0.36 + 0.14; color: root.video ? "#ff273657" : "#ff16403e" }
      GradientStop { position: 1; color: "#f51a242f" }
    }
    border.width: 1
    border.color: Qt.alpha(root.iris, pointer.containsMouse || root.popupOpen ? 0.85 : 0.37)
  }
  Row {
    id: row
    anchors.centerIn: parent
    spacing: Style.space(8)
    SizedImage {
      visible: !root.video && !!root.artwork
      anchors.verticalCenter: parent.verticalCenter
      width: 18; height: 18; crop: true; url: root.artwork
    }
    Waves { width: Style.space(32); amplitude: Style.space(16); anchors.verticalCenter: parent.verticalCenter; visible: !root.video && root.isPlaying }
    Text {
      visible: root.video || !root.isPlaying
      anchors.verticalCenter: parent.verticalCenter
      textFormat: Text.PlainText
      text: root.video ? (root.isPlaying ? "󰕧" : "󰏤") : "󰐊"
      font.family: root.bar?.fontFamily || Style.font.family
      font.pixelSize: Style.font.body
      color: root.peach
    }
    Text {
      anchors.verticalCenter: parent.verticalCenter
      textFormat: Text.PlainText
      text: root.title
      visible: text.length > 0
      width: Math.min(implicitWidth,Style.space(230))
      elide: Text.ElideRight
      font.family: (root.bar?.fontFamily || Style.font.family)
      font.pixelSize: Style.font.body
      font.weight: Font.DemiBold
      color: "#fff1e6"
    }
    Text {
      anchors.verticalCenter: parent.verticalCenter
      textFormat: Text.PlainText
      visible: !root.video && !!root.artist && !volumeFlash.running
      text: (root.title ? "·  " : "") + root.artist
      width: Math.min(implicitWidth,Style.space(220))
      elide: Text.ElideRight
      font.family: (root.bar?.fontFamily || Style.font.family)
      font.pixelSize: Style.font.body
      color: "#b2d8d6"
    }
    Text {
      anchors.verticalCenter: parent.verticalCenter
      textFormat: Text.PlainText
      text: (volumeFlash.running && !root.video ? "♫  " : "") + Math.round(root.level*100) + "%"
      font.pixelSize: 11; font.bold: true; color: root.peach
      visible: volumeFlash.running || pointer.containsMouse
    }
  }
  MouseArea {
    id: pointer
    anchors.fill: parent
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
    onClicked: function(mouse) {
      if (!root.showMedia) return
      else if (mouse.button === Qt.LeftButton && (mouse.modifiers & Qt.ShiftModifier)) root.flipMode = !root.flipMode
      else if (mouse.button === Qt.LeftButton) root.popupOpen = !root.popupOpen
      else root.control(mouse.button === Qt.MiddleButton ? "next" : "playPause")
    }
    onWheel: function(wheel) {
      if (wheel.modifiers & Qt.ShiftModifier) root.control(wheel.angleDelta.y > 0 ? "previous" : "next")
      else { root.setLevel(root.level + (wheel.angleDelta.y > 0 ? .04 : -.04)); volumeFlash.restart() }
    }
  }
  Timer { id: volumeFlash; interval: 1250 }
  readonly property real seconds: Math.max(0, activePlayer?.length || 0)
  property real elapsed: 0
  readonly property real progress: seconds > 0 ? Math.min(1,Math.max(0,elapsed/seconds)) : 0
  function clockText(t) {
    const n = Math.floor(Math.max(0, t || 0))
    const h = Math.floor(n / 3600)
    return (h ? h + ":" : "") + String(Math.floor(n / 60) % 60).padStart(h ? 2 : 1, "0") + ":" + String(n % 60).padStart(2, "0")
  }
  Timer {
    running: root.popupOpen && !!root.activePlayer
    interval: 500; repeat: true; triggeredOnStart: true
    onTriggered: root.elapsed = root.activePlayer?.position || 0
  }
  Loader {
    active: root.showMedia
    sourceComponent: PopupCard {
    id: popup
    anchorItem: root
    bar: root.bar
    owner: root
    open: root.popupOpen
    contentWidth: popup.fittedContentWidth(Style.space(446))
    contentHeight: popup.fittedContentHeight(column.implicitHeight)

    Column {
      id: column
      anchors.fill: parent
      spacing: Style.space(10)

      Rectangle {
        id: videoCard
        visible: root.video
        width: parent.width
        height: 140
        radius: 18
        border.color: "#435678"
        gradient: Gradient {
          orientation: Gradient.Horizontal
          GradientStop { position: 0; color: "#16233e" }
          GradientStop { position: 1; color: "#232845" }
        }
        Rectangle {
          id: poster
          x: 14; anchors.verticalCenter: parent.verticalCenter
          width: Math.min(150, videoCard.width * .37); height: width * .5625
          radius: 10; color: "#10192e"; border.color: "#364c76"
          SizedImage {
            anchors.fill: parent; anchors.margins: 2; crop: true
            url: root.video && root.popupOpen ? root.artwork : ""
          }
          Rectangle {
            anchors.centerIn: parent
            width: 40; height: 40; radius: 20
            color: posterButton.containsMouse ? "#ee466299" : "#ce1a2e51"
            Text {
              anchors.centerIn: parent; textFormat: Text.PlainText
              text: root.isPlaying ? "󰏤" : "󰐊"
              font.family: root.bar?.fontFamily || Style.font.family
              font.pixelSize: 24; color: "#edf4ff"
            }
            MouseArea {
              id: posterButton
              anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
              onClicked: root.control("playPause")
            }
          }
        }
        Column {
          x: poster.x + poster.width + 16; width: parent.width - x - 14
          anchors.verticalCenter: parent.verticalCenter
          spacing: 7
          Text {
            textFormat: Text.PlainText; color: root.iris; width: parent.width
            text: strings.t(root.isPlaying ? "watching" : "paused")
            elide: Text.ElideRight; font.pixelSize: 10; font.letterSpacing: 1.1; font.bold: true
          }
          Text {
            textFormat: Text.PlainText; color: "#f0f4ff"; width: parent.width
            text: root.title || root.mediaLabel
            font.pixelSize: 17; font.bold: true; wrapMode: Text.Wrap
            maximumLineCount: 3; elide: Text.ElideRight
          }
          Text {
            textFormat: Text.PlainText; color: "#bacbe8"; width: parent.width
            text: root.artist || String(root.activePlayer?.identity || "").slice(0,100)
            font.pixelSize: 13; elide: Text.ElideRight
          }
        }
      }

      Rectangle {
        id: deck
        visible: !root.video
        width: parent.width
        height: 194
        radius: 19
        border.color: "#446863"
        gradient: Gradient {
          orientation: Gradient.Horizontal
          GradientStop { position: 0; color: "#102833" }
          GradientStop { position: .27 + 0.2; color: "#1d4845" }
          GradientStop { position: 1; color: "#15212b" }
        }
        Image {
          anchors.fill: parent; anchors.margins: 2
          source: root.popupOpen && !root.video ? root.artwork : ""
          sourceSize: Qt.size(6,6); opacity: .14
          asynchronous: true; smooth: true; fillMode: Image.Stretch
        }
        readonly property bool spinning: popup.visible && root.popupOpen && root.moving
        Rectangle {
          anchors.centerIn: vinyl
          width: 158 + (root.levels[1] || 0)*.09
          height: width
          radius: width/2
          color: Qt.alpha(root.iris,.16)
          Behavior on width { NumberAnimation { duration: Style.duration(85) } }
        }
        Rectangle {
          id: vinyl
          x: root.artwork ? 62 : 22; y: 21
          width: 152; height: width; radius: width/2
          color: "#080a16"; border.color: "#7677a2"; border.width: 1
          layer.enabled: deck.spinning
          layer.smooth: true
          FrameAnimation {
            running: deck.spinning
            onTriggered: vinyl.rotation = (vinyl.rotation + Math.min(frameTime,0.05)*360/6.3) % 360
          }
          Repeater {
            model: 15
            Rectangle {
              required property int index
              anchors.centerIn: parent
              width: 146-index*4.4; height: width; radius: width/2
              color: "transparent"
              border.color: index%4 === 0 ? "#414461" : "#23253b"
            }
          }
          Canvas {
            anchors.fill: parent
            onPaint: {
              let c=getContext("2d")
              for(let i=0;i<2;i++){
                for(let j=0;j<20;j++){
                  let a=.33+i*Math.PI+j*.029
                  c.beginPath(); c.arc(76,76,72,a,a+.03); c.arc(76,76,41,a+.03,a,true); c.closePath()
                  c.fillStyle=Qt.rgba(.76,.80,1,.20*Math.sin(Math.PI*j/20)); c.fill()
                }
              }
            }
          }
          Rectangle {
            anchors.centerIn: parent; width: 76; height: 76; radius: 38
            color: "#b78394"; border.color: root.peach
            Text { anchors.centerIn: parent; textFormat: Text.PlainText; text: "♫"; color: "#191632"; font.pixelSize: 41 }
            SizedImage {
              anchors.centerIn: parent; width: 66; height: 66
              crop: true; cache: false
              url: !root.video && popup.visible && root.activePlayer ? root.artwork : ""
            }
            Rectangle {
              anchors.centerIn: parent; width: 98; height: 98; radius: 49
              color: "transparent"; border.width: 16; border.color: "#10101e"
            }
            Rectangle {
              anchors.centerIn: parent; width: 70; height: 70; radius: 35
              color: "transparent"; border.color: root.peach; border.width: 2
            }
            Rectangle { anchors.centerIn: parent; width: 9; height: 9; radius: 5; color: "#101020"; border.color: "#ffdfbd" }
          }
          Rectangle { x: 73; y: 5; width: 6; height: 3; radius: 1.5; color: root.peach }
        }
        Rectangle {
          id: sleeve
          x: 15; y: 18; width: 158; height: 158; radius: 5
          visible: !!root.artwork
          color: "#131f29"; border.color: "#65ffffff"
          SizedImage { anchors.fill: parent; anchors.margins: 2; crop: true; url: !root.video && root.popupOpen ? root.artwork : "" }
          Rectangle { x: 6; y: 2; width: 1; height: parent.height-4; color: "#40ffffff" }
          Rectangle { x: 8; y: 2; width: 2; height: parent.height-4; color: "#45000000" }
        }
        Column {
          x: root.artwork ? 232 : 196; width: parent.width-x-16
          anchors.verticalCenter: parent.verticalCenter
          spacing: 8
          Row {
            spacing: 7
            Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 7; height: 7; radius: 4; color: root.isPlaying ? "#ffac91" : root.iris; opacity: .6 + .4*root.phase }
            Text { textFormat: Text.PlainText; text: strings.t(root.isPlaying ? "playing" : "paused") + (root.yandex ? "  /  " + strings.t("yandex") : ""); color: root.peach; font.pixelSize: 10; font.letterSpacing: 1.15; font.bold: true }
          }
          Text {
            textFormat: Text.PlainText; text: root.title
            width: parent.width; color: "#fff0df"; font.pixelSize: 20; font.bold: true
            wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight
          }
          Text {
            textFormat: Text.PlainText; text: root.artist || root.activePlayer?.identity || ""
            width: parent.width; color: "#b5dfd9"; font.pixelSize: 14; elide: Text.ElideRight
          }
          Waves { width: parent.width; bars: 35; amplitude: 38; gap: 2 }
        }
      }
      Row {
        width: parent.width; spacing: 5
        visible: root.seconds > 0
        Text { anchors.verticalCenter: parent.verticalCenter; textFormat: Text.PlainText; text: root.clockText(seek.liveValue*root.seconds); color: root.peach; width: root.seconds >= 3600 ? 62 : 44; font.pixelSize: 12 }
        PanelSlider {
          id: seek
          trackHeight: 5; knobSize: 12
          width: parent.width - (root.seconds >= 3600 ? 134 : 98); bar: root.bar
          enabled: !!root.activePlayer?.canSeek
          value: root.progress
          fillColor: root.iris; knobColor: root.peach; trackColor: "#284846"
          onReleased: function(v) { if (root.activePlayer?.canSeek) root.activePlayer.position = v*root.seconds }
        }
        Text { anchors.verticalCenter: parent.verticalCenter; textFormat: Text.PlainText; text: root.clockText(root.seconds); color: root.iris; width: 44; horizontalAlignment: Text.AlignRight; font.pixelSize: 12 }
      }
      Row {
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: 17
        Repeater {
          model: root.video ? ["back10","playPause","forward10"] : ["back10","previous","playPause","next","forward10"]
          Rectangle {
            required property string modelData
            readonly property bool jump: modelData === "back10" || modelData === "forward10"
            enabled: jump ? !!root.activePlayer?.canSeek && root.seconds > 0 : true
            opacity: enabled ? 1 : .35
            border.width: mainKey ? 0 : 1
            border.color: touch.containsMouse ? root.peach : "#355954"
            readonly property bool mainKey: modelData === "playPause"
            anchors.verticalCenter: parent.verticalCenter
            width: mainKey ? 50 : 38; height: width; radius: width/2
            color: mainKey ? Qt.tint(root.peach,Qt.alpha(root.iris,0.28)) : "#182f33"
            scale: touch.pressed ? .91 : touch.containsMouse ? 1.08 : 1
            Behavior on scale { NumberAnimation { duration: Style.duration(130); easing.type: Easing.OutCubic } }
            Text {
              textFormat: Text.PlainText
              anchors.centerIn: parent
              text: parent.jump ? (parent.modelData === "back10" ? "−10" : "+10") : parent.mainKey ? (root.isPlaying ? "󰏤" : "󰐊") : (parent.modelData === "previous" ? "󰒮" : "󰒭")
              color: parent.mainKey ? "#17162c" : "#daf8ee"
              font.family: root.bar?.fontFamily || Style.font.family
              font.pixelSize: parent.jump ? 13 : parent.mainKey ? 27 : 21
            }
            MouseArea { id: touch; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.control(parent.modelData) }
          }
        }
      }
      Row {
        width: parent.width
        spacing: 8
        Text {
          anchors.verticalCenter: parent.verticalCenter
          textFormat: Text.PlainText
          text: root.level <= 0 ? "󰝟" : "󰕾"
          color: root.peach
          font.family: root.bar?.fontFamily || Style.font.family
          font.pixelSize: 17
          width: 20
          MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: root.toggleMute()
          }
        }
        Text {
          anchors.verticalCenter: parent.verticalCenter
          textFormat: Text.PlainText
          text: root.mediaLabel
          font.pixelSize: 12
          color: root.iris
          width: 60
        }
        PanelSlider {
          id: volume
          trackHeight: 8; knobSize: 16
          maximum: root.maxLevel
          width: parent.width - 20 - 60 - 42 - 24
          bar: root.bar
          enabled: !!root.activePlayer
          value: root.level
          fillColor: Qt.tint(root.iris,Qt.alpha(root.peach,root.phase * 0.65))
          knobColor: root.peach
          trackColor: Qt.alpha(root.iris,0.22)
          opacity: root.level <= 0 ? 0.55 : 1
          onMoved: function(v) { root.setLevel(Math.abs(v - 1) < 0.01 ? 1 : v) }
          onRightClicked: root.toggleMute()
          Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: 2; height: volume.trackHeight + 6; radius: 1
            x: volume.trackX(1 / volume.maximum) - width / 2
            visible: Math.abs(volume.trackX(volume.progress) - x) > volume.knobSize / 2 + 2
            color: root.peach
          }
        }
        Text {
          anchors.verticalCenter: parent.verticalCenter
          textFormat: Text.PlainText
          width: 42
          horizontalAlignment: Text.AlignRight
          text: Math.round(volume.liveValue*100) + "%"
          color: root.peach
          font.pixelSize: 12
        }
      }

      PanelSeparator {
        visible: root.sourcePlayers.length > 1
        foreground: (root.bar?.foreground || Commons.Color.foreground)
      }

      Column {
        id: sourceList
        visible: root.sourcePlayers.length > 1
        width: parent.width
        spacing: Style.space(4)

        Repeater {
          model: root.sourcePlayers

          BorderSurface {
            id: sourceRow
            required property var modelData

            readonly property var player: modelData
            readonly property bool selected: root.activePlayer && player
              && root.activePlayer === player
            readonly property string sourceTitle: player ? (player.trackTitle || player.identity || player.desktopEntry || I18n.t("media.mediaSource")) : I18n.t("media.mediaSource")
            readonly property string sourceDetail: player && player.trackArtist ? player.trackArtist : (player && player.identity ? player.identity : "")

            width: sourceList.width
            height: sourceInner.implicitHeight + Style.space(10)
            radius: Style.spacing.labelGap
            color: selected ? Style.selectedFillFor((root.bar?.foreground || Commons.Color.foreground), Commons.Color.accent) : "transparent"
            borderSpec: selected ? Border.controlSpec("normal", (root.bar?.foreground || Commons.Color.foreground), Commons.Color.accent) : Border.none()

            Row {
              id: sourceInner
              anchors.left: parent.left
              anchors.right: parent.right
              anchors.verticalCenter: parent.verticalCenter
              anchors.leftMargin: sourceRow.borderLeft + Style.space(8)
              anchors.rightMargin: sourceRow.borderRight + Style.space(8)
              spacing: Style.space(8)

              Text {
                textFormat: Text.PlainText
                text: (sourceRow.selected ? root.video : MediaKind.isVideo(sourceRow.player)) ? "󰕧" : "♫"
                color: (root.bar?.foreground || Commons.Color.foreground)
                font.family: (root.bar?.fontFamily || Style.font.family)
                font.pixelSize: Style.font.body
                width: Style.space(18)
                horizontalAlignment: Text.AlignHCenter
                anchors.verticalCenter: parent.verticalCenter
              }

              Column {
                width: parent.width - Style.space(26)
                spacing: Style.space(1)
                anchors.verticalCenter: parent.verticalCenter

                Text {
                  textFormat: Text.PlainText
                  text: sourceRow.sourceTitle
                  color: (root.bar?.foreground || Commons.Color.foreground)
                  font.family: (root.bar?.fontFamily || Style.font.family)
                  font.pixelSize: Style.font.bodySmall
                  font.bold: sourceRow.selected
                  elide: Text.ElideRight
                  width: parent.width
                }

                Text {
                  textFormat: Text.PlainText
                  text: sourceRow.sourceDetail
                  color: Qt.darker((root.bar?.foreground || Commons.Color.foreground), 1.5)
                  font.family: (root.bar?.fontFamily || Style.font.family)
                  font.pixelSize: Style.font.caption
                  elide: Text.ElideRight
                  width: parent.width
                  visible: text !== ""
                }
              }
            }

            MouseArea {
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: root.chosen = sourceRow.player
            }
          }
        }
      }
    }
  }
  }
}
