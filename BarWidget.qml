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

  // ---------- Сервер ----------
  // Доступ — по SSH-ключу, пароля на диске нет. Хост, порт и логин лежат в
  // ~/.config/omarchy-links/server.conf (600): репозиторий публичный.
  readonly property string serverFile: home + "/.config/omarchy-links/server.conf"
  property string serverHost: ""
  property string serverPort: "22"
  property string serverUser: "root"
  property string serverOutput: ""
  property bool serverBusy: false
  property bool rebootArmed: false

  function parseServer(text) {
    var map = {}
    var lines = String(text || "").split("\n")
    for (var i = 0; i < lines.length && i < 20; i++) {
      var line = lines[i].trim()
      if (line === "" || line.charAt(0) === "#") continue
      var eq = line.indexOf("=")
      if (eq <= 0) continue
      map[line.slice(0, eq).trim().toLowerCase()] = line.slice(eq + 1).trim()
    }
    // Только то, что безопасно подставить в аргументы ssh.
    if (/^[A-Za-z0-9.:-]+$/.test(map.host || "")) root.serverHost = map.host
    if (/^[0-9]{1,5}$/.test(map.port || "")) root.serverPort = map.port
    if (/^[a-z_][a-z0-9_-]*$/.test(map.user || "")) root.serverUser = map.user
  }

  readonly property var sshBase: ["-p", serverPort, "-o", "BatchMode=yes",
    "-o", "ConnectTimeout=8", "-o", "StrictHostKeyChecking=accept-new",
    serverUser + "@" + serverHost]

  function checkServer() {
    if (root.serverHost === "" || serverCheck.running) return
    root.serverBusy = true
    root.serverOutput = ""
    root.rebootArmed = false
    serverCheck.running = true
  }

  function rebootServer() {
    if (root.serverHost === "" || serverReboot.running) return
    if (!root.rebootArmed) { root.rebootArmed = true; return }
    root.rebootArmed = false
    root.serverBusy = true
    root.serverOutput = strings.t("server.rebooting")
    serverReboot.running = true
  }

  Process {
    id: serverConfig
    command: ["cat", root.serverFile]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.parseServer(text)
    }
  }

  Process {
    id: serverCheck
    command: ["ssh"].concat(root.sshBase).concat([
      "uptime; free -m | sed -n '2p'; df -h / | tail -1; systemctl --failed --no-legend | head -3"])
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.serverOutput = text.trim()
    }
    stderr: StdioCollector {
      waitForEnd: true
      onStreamFinished: if (text.trim() !== "") root.serverOutput = text.trim()
    }
    onExited: function (code) {
      root.serverBusy = false
      if (code !== 0 && root.serverOutput.indexOf("reboot") < 0 && root.serverOutput === "")
        root.serverOutput = strings.t("server.failed")
    }
  }

  Process {
    id: serverReboot
    command: ["ssh"].concat(root.sshBase).concat(["systemctl reboot"])
    onExited: function () {
      root.serverBusy = false
      root.serverOutput = strings.t("server.rebootSent")
    }
  }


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
    function check(): void {
      root.popupOpen = true
      root.checkServer()
    }
  }

  Component.onCompleted: serverConfig.running = true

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

  // Редактирование списка. Сначала создаём локальную копию, если её нет:
  // иначе редактор открыл бы пустой файл вместо текущего списка. После
  // закрытия панели список перечитывается при следующем открытии.
  Process {
    id: prepareEdit
    command: ["sh", "-c",
      "mkdir -p \"$HOME/.config/omarchy-links\" && " +
      "if [ ! -s \"$1\" ]; then cp \"$2\" \"$1\" && chmod 600 \"$1\"; fi",
      "links-edit", root.userFile, root.shippedFile]
    onExited: function (code) {
      if (code === 0)
        editFile.running = true
    }
  }

  Process {
    id: editFile
    command: ["omarchy-launch-terminal", "nvim", root.userFile]
    onExited: function () { root.reload() }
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
    contentWidth: popup.fittedContentWidth(Style.space(460))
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

      Grid {
        id: grid
        width: column.width
        columns: 2
        spacing: Style.space(6)

        Repeater {
          model: root.links
          Button {
            required property var modelData
            width: (grid.width - grid.spacing) / 2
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
      }

      Row {
        width: column.width
        spacing: Style.space(6)

        Button {
          id: openAllButton
          width: editButton.visible ? (parent.width - parent.spacing) / 2 : parent.width
          visible: root.links.length > 1
          text: strings.t("openAll")
          foreground: Commons.Color.popups.text
          fontFamily: Style.font.family
          onClicked: {
            root.openAll()
            root.close()
          }
        }

        Button {
          id: editButton
          width: openAllButton.visible ? (parent.width - parent.spacing) / 2 : parent.width
          text: strings.t("edit")
          tooltipText: strings.t("editHint").arg(root.userFile)
          foreground: Commons.Color.popups.text
          fontFamily: Style.font.family
          onClicked: {
            root.close()
            prepareEdit.running = true
          }
        }
      }

      // ---------- Сервер: быстрая проверка ----------
      Column {
        width: column.width
        spacing: Style.space(4)
        visible: root.serverHost !== ""

        Rectangle {
          width: parent.width
          height: 1
          color: Commons.Color.popups.text
          opacity: 0.15
        }

        Text {
          textFormat: Text.PlainText
          text: strings.t("server.title").arg(root.serverUser + "@" + root.serverHost)
          color: Commons.Color.popups.text
          font.family: Style.font.family
          font.pixelSize: Style.font.caption
          opacity: 0.7
        }

        Row {
          width: parent.width
          spacing: Style.space(6)

          Button {
            text: root.serverBusy ? strings.t("server.checking") : strings.t("server.check")
            enabled: !root.serverBusy
            foreground: Commons.Color.popups.text
            fontFamily: Style.font.family
            onClicked: root.checkServer()
          }

          Button {
            text: root.rebootArmed ? strings.t("server.rebootConfirm") : strings.t("server.reboot")
            enabled: !root.serverBusy
            active: root.rebootArmed
            foreground: Commons.Color.popups.text
            fontFamily: Style.font.family
            onClicked: root.rebootServer()
          }
        }

        Text {
          textFormat: Text.PlainText
          visible: root.serverOutput !== ""
          width: parent.width
          wrapMode: Text.WordWrap
          text: root.serverOutput
          color: Commons.Color.popups.text
          font.family: Style.font.family
          font.pixelSize: Style.font.caption
          opacity: 0.85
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
