import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// Sites kept one click from the bar. The list is a plain TSV so it can be
// edited in a terminal; every URL goes to the default browser in one shell
// call, so a value that is not a bare https URL is dropped on load.
BarWidget {
  id: root
  moduleName: "io.github.amiradelevich.links"

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  readonly property string home: Quickshell.env("HOME") || ""
  readonly property string userFile: home + "/.config/omarchy-links/links.tsv"
  readonly property string shippedFile: Qt.resolvedUrl("links.tsv").toString().replace(/^file:\/\//, "")

  property var links: []
  property var queue: []
  property bool popupOpen: false

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  // name<TAB>url, # starts a comment. 40 entries is plenty for a dropdown and
  // keeps a runaway file from filling the shell's memory.
  function parse(text) {
    var out = []
    var lines = String(text || "").split("\n")
    for (var i = 0; i < lines.length && out.length < 40; i++) {
      var line = lines[i].trim()
      if (line === "" || line.charAt(0) === "#")
        continue
      var tab = line.indexOf("\t")
      if (tab <= 0)
        continue
      var name = line.slice(0, tab).trim()
      var url = line.slice(tab + 1).trim()
      if (name === "" || name.length > 80)
        continue
      // The URL is handed to a shell command, so only a plain https URL passes:
      // no quotes, spaces, or command punctuation.
      if (!/^https:\/\/[A-Za-z0-9._~:\/?#\[\]@!$&'()*+,;=%-]+$/.test(url))
        continue
      out.push({ name: name, url: url })
    }
    return out
  }

  function reload() {
    userLinks.running = true
  }

  function open(url) {
    root.bar.run("omarchy launch browser '" + url + "'")
  }

  function openAll() {
    if (root.links.length === 0)
      return
    root.queue = root.links.map(function (link) { return link.url })
    opener.running = true
  }

  function close() { root.popupOpen = false }

  // The bar icon is not the only way in: the add-on opens the list over IPC
  // right after installing, and a keybind can do the same.
  ShellIpc {
    target: "io.github.amiradelevich.links"
    function open(): void {
      root.reload()
      root.popupOpen = true
    }
    function close(): void { root.close() }
    function toggle(): void {
      if (!root.popupOpen)
        root.reload()
      root.popupOpen = !root.popupOpen
    }
    function openAll(): void { root.openAll() }
  }

  Process {
    id: userLinks
    command: ["cat", root.userFile]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.links = root.parse(text)
    }
    onExited: function (code) {
      // No personal list yet: show the one shipped with the plugin.
      if (code !== 0)
        shippedLinks.running = true
    }
  }

  Process {
    id: shippedLinks
    command: ["cat", root.shippedFile]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.links = root.parse(text)
    }
  }

  // Chrome opens each tab in turn; a short gap keeps it from dropping them.
  Timer {
    id: opener
    interval: 350
    repeat: true
    running: false
    onTriggered: {
      if (root.queue.length === 0) {
        opener.running = false
        return
      }
      var url = root.queue[0]
      root.queue = root.queue.slice(1)
      root.open(url)
    }
  }

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: "󰖟"
    tooltipText: strings.t("tooltip")
    onPressed: function (mouseButton) {
      if (mouseButton === Qt.RightButton) {
        root.openAll()
        return
      }
      root.popupOpen = !root.popupOpen
      if (root.popupOpen)
        root.reload()
    }
  }

  PopupCard {
    id: popup
    anchorItem: root
    bar: root.bar
    owner: root
    open: root.popupOpen
    contentWidth: popup.fittedContentWidth(Style.space(320))
    contentHeight: popup.fittedContentHeight(column.implicitHeight)

    Column {
      id: column
      width: parent.width
      spacing: Style.space(6)

      Text {
        textFormat: Text.PlainText
        text: strings.t("title")
        color: Commons.Color.popups.text
        font.family: Style.font.family
        font.pixelSize: Style.font.subtitle
        font.bold: true
      }

      Text {
        textFormat: Text.PlainText
        visible: root.links.length === 0
        text: strings.t("empty")
        color: Commons.Color.popups.text
        font.family: Style.font.family
        font.pixelSize: Style.font.body
      }

      Repeater {
        model: root.links
        Button {
          required property var modelData
          width: column.width
          text: modelData.name
          tooltipText: modelData.url
          foreground: Commons.Color.popups.text
          fontFamily: Style.font.family
          onClicked: {
            root.open(modelData.url)
            root.close()
          }
        }
      }

      Button {
        width: column.width
        visible: root.links.length > 1
        text: strings.t("openAll")
        foreground: Commons.Color.popups.text
        fontFamily: Style.font.family
        onClicked: {
          root.openAll()
          root.close()
        }
      }

      Text {
        textFormat: Text.PlainText
        width: column.width
        wrapMode: Text.WordWrap
        text: strings.t("hint").arg(root.userFile)
        opacity: 0.6
        color: Commons.Color.popups.text
        font.family: Style.font.family
        font.pixelSize: Style.font.caption
      }
    }
  }
}
