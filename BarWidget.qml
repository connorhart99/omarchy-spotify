import QtQuick
import Quickshell.Services.Mpris
import qs.Ui
import qs.Commons
import qs.Commons as Commons

BarWidget {
  id: root
  moduleName: "connor.spotify"

  readonly property var players: {
    var list = []
    var all = Mpris.players ? Mpris.players.values : []
    for (var i = 0; i < all.length; i++) {
      var p = all[i]
      if (!p) continue
      var id = String(p.identity || "").toLowerCase()
      var entry = String(p.desktopEntry || "").toLowerCase()
      var dbus = String(p.dbusName || "").toLowerCase()
      if (id.indexOf("spotify") !== -1 || entry.indexOf("spotify") !== -1 || dbus.indexOf("spotify") !== -1) list.push(p)
    }
    return list
  }
  readonly property var player: {
    for (var i = 0; i < players.length; i++) {
      if (players[i].isPlaying) return players[i]
    }
    return players.length > 0 ? players[0] : null
  }

  readonly property color fg: bar ? bar.foreground : Commons.Color.foreground
  readonly property string monoFont: bar ? bar.fontFamily : Style.font.family

  readonly property bool hasPlayer: player !== null
  readonly property bool isPlaying: !!player && !!player.isPlaying
  readonly property string title: player ? (player.trackTitle || "") : ""
  readonly property string artist: player ? (player.trackArtist || "") : ""
  readonly property string tooltip: hasPlayer
    ? (title !== "" ? title + (artist !== "" ? " — " + artist : "") : strings.t("nothingPlaying"))
    : strings.t("openSpotify")

  property bool popupOpen: false
  readonly property bool opened: popupOpen
  readonly property bool acceptsUnderFullscreen: true

  // Position in seconds, refreshed while the popup is open; MPRIS position
  // only updates on change, so a slow tick keeps the elapsed time honest.
  property real posSec: 0
  readonly property real lenSec: player && player.length > 0 ? player.length : 0
  readonly property real shownPos: Math.min(root.posSec, lenSec > 0 ? lenSec : root.posSec)
  readonly property real progress: lenSec > 0 ? Math.max(0, Math.min(1, shownPos / lenSec)) : 0

  function close() { popupOpen = false }
  function open() { if (hasPlayer) { syncPosition(); popupOpen = true } }
  function toggle() { popupOpen ? close() : open() }
  function syncPosition() { posSec = player ? Math.max(0, player.position || 0) : 0 }

  function formatTime(seconds) {
    var s = Math.max(0, Math.round(seconds || 0))
    var h = Math.floor(s / 3600)
    var m = Math.floor((s % 3600) / 60)
    var sec = s % 60
    var ss = (sec < 10 ? "0" : "") + sec
    if (h > 0) return h + ":" + (m < 10 ? "0" : "") + m + ":" + ss
    return m + ":" + ss
  }

  function seekTo(fraction) {
    if (!player || lenSec <= 0 || !player.canSeek) return
    var target = Math.max(0, Math.min(1, fraction)) * lenSec
    player.seek(target - shownPos)
    posSec = target
  }

  // Focus-or-launch exactly like the Ctrl+Alt+S shortcut: unpark the
  // existing window onto the current workspace as a normal tile (so
  // Super+W parks it again instead of quitting), or launch if closed.
  // MPRIS raise() must not be used here: it surfaces a parked window
  // without unparking it, outside the tile layout.
  function openSpotify() {
    if (!root.bar) return
    root.bar.run("addr=$(hyprctl clients -j | jq -r '[.[]|select((.class|ascii_downcase)==\"spotify\")]|sort_by([if .workspace.name==\"special:parked\" then 1 else 0 end, .focusHistoryID // 999999])|.[0].address // empty'); if [ -n \"$addr\" ]; then hyprctl eval \"local ws = hl.get_active_workspace(); local name = (ws and ws.name and ws.name:sub(1, 8) ~= 'special:') and ws.name or nil; if not name then local m = hl.get_active_monitor(); name = (m and m.active_workspace and m.active_workspace.name) or '1' end; hl.dispatch(hl.dsp.window.move({workspace = name, follow = false, window = 'address:$addr'})); hl.dispatch(hl.dsp.focus({window = 'address:$addr'}))\" >/dev/null 2>&1; else uwsm-app -- /usr/bin/spotify; fi")
  }

  function playPause() {
    if (!player) return
    if (player.isPlaying && player.canPause) player.pause()
    else if (!player.isPlaying && player.canPlay) player.play()
    else if (player.canTogglePlaying) player.togglePlaying()
  }

  Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  ShellIpc {
    target: "connor.spotify"
    function open(): void { root.open() }
    function close(): void { root.close() }
    function show(): void { root.open() }
    function hide(): void { root.close() }
    function toggle(): void { root.toggle() }
  }

  Timer {
    interval: 500
    repeat: true
    running: root.popupOpen && root.hasPlayer
    onTriggered: root.syncPosition()
  }

  Connections {
    target: root.player
    function onTrackTitleChanged() { root.syncPosition() }
    function onIsPlayingChanged() { root.syncPosition() }
  }

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  BarIconButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: "󰓇"
    tooltipText: root.tooltip

    onPressed: function(b) {
      if (b === Qt.MiddleButton) {
        if (root.hasPlayer) root.playPause()
      } else if (b === Qt.LeftButton) {
        if (!root.hasPlayer) {
          if (root.bar) root.bar.run("uwsm-app -- spotify")
        } else {
          root.toggle()
        }
      }
    }
    onWheelMoved: function(delta) {
      if (!root.player) return
      if (delta > 0 && root.player.canGoPrevious) root.player.previous()
      else if (delta < 0 && root.player.canGoNext) root.player.next()
    }
  }

  PopupCard {
    id: popup
    anchorItem: root
    bar: root.bar
    owner: root
    open: root.popupOpen
    padding: 0
    contentWidth: popup.fittedContentWidth(Style.space(320))
    contentHeight: popup.fittedContentHeight(column.implicitHeight)

    Column {
      id: column
      anchors.fill: parent
      spacing: Style.space(14)

      Item { width: 1; height: Style.space(14) }

      Item {
        width: parent.width
        height: headerCol.implicitHeight

        Column {
          id: headerCol
          anchors.centerIn: parent
          width: parent.width - Style.space(72)
          spacing: Style.space(4)

          Text {
            textFormat: Text.PlainText
            text: root.title || strings.t("nothingPlaying")
            color: root.fg
            font.family: root.monoFont
            font.pixelSize: Style.font.subtitle
            font.bold: true
            elide: Text.ElideRight
            horizontalAlignment: Text.AlignHCenter
            width: parent.width
          }

          Text {
            textFormat: Text.PlainText
            text: root.artist
            color: Qt.darker(root.fg, 1.3)
            font.family: root.monoFont
            font.pixelSize: Style.font.bodySmall
            elide: Text.ElideRight
            horizontalAlignment: Text.AlignHCenter
            width: parent.width
            visible: text !== ""
          }
        }

        Button {
          anchors.top: parent.top
          anchors.right: parent.right
          anchors.rightMargin: Style.space(8)
          iconText: "󰏌"
          foreground: root.fg
          tooltipText: strings.t("openInSpotify")
          horizontalPadding: Style.spacing.controlPaddingX
          verticalPadding: Style.spacing.controlPaddingY
          onClicked: { root.openSpotify(); root.close() }
        }
      }

      Item {
        width: parent.width
        height: progressCol.implicitHeight
        visible: root.hasPlayer

        Column {
          id: progressCol
          anchors.left: parent.left
          anchors.right: parent.right
          anchors.leftMargin: Style.space(16)
          anchors.rightMargin: Style.space(16)
          spacing: Style.space(6)

        Item {
          id: track
          width: parent.width
          height: Style.space(18)

          Rectangle {
            anchors.fill: parent
            anchors.verticalCenter: parent.verticalCenter
            height: Style.space(6)
            radius: 0
            color: Qt.darker(root.fg, 2.2)
            opacity: 0.55
          }

          Rectangle {
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width * root.progress
            height: Style.space(6)
            radius: 0
            color: Commons.Color.accent
          }

          Rectangle {
            x: Math.max(0, Math.min(parent.width - width, parent.width * root.progress - width / 2))
            anchors.verticalCenter: parent.verticalCenter
            width: Style.space(12)
            height: parent.height
            radius: 0
            color: Commons.Color.accent
            border.width: Math.max(1, Style.space(1))
            border.color: root.fg
          }

          MouseArea {
            anchors.fill: parent
            cursorShape: root.player && root.player.canSeek ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: function(mouse) { root.seekTo(mouse.x / width) }
          }
        }

        Row {
          width: parent.width
          spacing: Style.space(6)

          Text {
            id: elapsedLabel
            textFormat: Text.PlainText
            text: root.formatTime(root.shownPos)
            color: Qt.darker(root.fg, 1.4)
            font.family: root.monoFont
            font.pixelSize: Style.font.caption
          }

          Item {
            width: Math.max(0, parent.width - elapsedLabel.implicitWidth - totalLabel.implicitWidth - parent.spacing * 2)
            height: 1
          }

          Text {
            id: totalLabel
            textFormat: Text.PlainText
            text: root.formatTime(root.lenSec)
            color: Qt.darker(root.fg, 1.4)
            font.family: root.monoFont
            font.pixelSize: Style.font.caption
          }
        }
        }
      }

      Item {
        width: parent.width
        height: notRunningText.implicitHeight
        visible: !root.hasPlayer

        Text {
          id: notRunningText
          anchors.left: parent.left
          anchors.leftMargin: Style.space(16)
          textFormat: Text.PlainText
          text: strings.t("notRunning")
          color: Qt.darker(root.fg, 1.4)
          font.family: root.monoFont
          font.pixelSize: Style.font.bodySmall
        }
      }

      BorderSurface {
        width: parent.width
        height: width / 3
        radius: 0
        clip: true
        color: Style.normalFillFor(root.fg, Commons.Color.accent)
        borderSpec: Border.controlSpec("normal", root.fg, Commons.Color.accent)
        visible: root.hasPlayer

        Row {
          anchors.fill: parent
          spacing: 0
          LayoutMirroring.enabled: false
          LayoutMirroring.childrenInherit: true

          Button {
            width: (parent.width - Style.space(2)) / 3
            height: parent.height
            radius: 0
            iconText: "󰒮"
            foreground: root.fg
            horizontalPadding: 0
            verticalPadding: 0
            iconSize: Style.font.displayLarge
            enabled: !!root.player && root.player.canGoPrevious
            opacity: enabled ? 1.0 : 0.4
            onClicked: if (root.player) root.player.previous()
          }

          Rectangle {
            width: Style.space(1)
            height: parent.height
            color: root.fg
            opacity: 0.18
          }

          Button {
            width: (parent.width - Style.space(2)) / 3
            height: parent.height
            radius: 0
            iconText: root.isPlaying ? "󰏤" : "󰐊"
            foreground: root.fg
            horizontalPadding: 0
            verticalPadding: 0
            iconSize: Style.font.displayLarge
            enabled: !!root.player && (root.player.canTogglePlaying || root.player.canPlay || root.player.canPause)
            opacity: enabled ? 1.0 : 0.4
            onClicked: root.playPause()
          }

          Rectangle {
            width: Style.space(1)
            height: parent.height
            color: root.fg
            opacity: 0.18
          }

          Button {
            width: (parent.width - Style.space(2)) / 3
            height: parent.height
            radius: 0
            iconText: "󰒭"
            foreground: root.fg
            horizontalPadding: 0
            verticalPadding: 0
            iconSize: Style.font.displayLarge
            enabled: !!root.player && root.player.canGoNext
            opacity: enabled ? 1.0 : 0.4
            onClicked: if (root.player) root.player.next()
          }
        }
      }
    }
  }
}
