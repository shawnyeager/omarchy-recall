import QtQuick
import QtQuick.Shapes
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// Top search bar: Recall mark, removable scope chip, editable query input with custom caret,
// inline Tab suggestion chip, Scope Picker trigger, and Refresh button.
Item {
  id: header

  required property var card
  readonly property var app: card.app
  readonly property var strings: card.strings
  readonly property alias searchInput: filterInput
  readonly property int pillHeight: Math.max(Style.space(28), Style.font.body + Style.space(14))
  readonly property bool rtl: Commons.I18n.rightToLeft

  height: card.headerHeight

  Row {
    id: leadingHeader
    anchors.left: parent.left
    anchors.leftMargin: Style.space(18)
    anchors.verticalCenter: parent.verticalCenter
    spacing: Style.space(10)

    Item {
      id: logo
      readonly property bool active: header.app.filterText !== "" || header.app.activeKind !== "all"
      width: Style.space(18)
      height: Style.space(18)
      anchors.verticalCenter: parent.verticalCenter
      opacity: active ? 0.96 : 0.78

      Shape {
        width: 18
        height: 18
        anchors.centerIn: parent
        scale: parent.width / 18
        antialiasing: true
        layer.enabled: true
        layer.samples: 4

        ShapePath {
          strokeWidth: -1
          strokeColor: "transparent"
          fillRule: ShapePath.OddEvenFill
          fillColor: logo.active ? header.card.selectedText : header.card.foreground
          PathSvg {
            path: "M9 1C13.418 1 17 4.582 17 9C17 13.418 13.418 17 9 17C4.582 17 1 13.418 1 9V3C1 1.895 1.895 1 3 1ZM8 3V8H4V10H10V3Z"
          }
        }
      }
    }

    CornerRectangle {
      id: scopeChip
      visible: header.app.activeKind !== "all"
      anchors.verticalCenter: parent.verticalCenter
      width: chipRow.implicitWidth + Style.space(18)
      height: Math.max(Style.space(26), Style.font.body + Style.space(12))
      radius: Math.min(header.card.cornerRadius, Style.space(6))
      color: chipMouse.containsMouse ? header.card.accent(0.22, 0.22) : header.card.accent(0.15, 0.14)
      border.width: Style.normalBorderWidth
      border.color: chipMouse.containsMouse ? header.card.accent(0.48, 0.48) : header.card.accent(0.34, 0.30)

      Behavior on color { ColorAnimation { duration: Style.duration(100) } }

      Row {
        id: chipRow
        anchors.centerIn: parent
        spacing: Style.space(6)

        Rectangle {
          visible: header.app.activeKind === "live"
          anchors.verticalCenter: parent.verticalCenter
          width: Style.space(7)
          height: width
          radius: width / 2
          color: header.app.liveWaiting ? Commons.Color.urgent : header.card.selectedText
        }

        KindIcon {
          visible: header.app.activeKind !== "live"
          anchors.verticalCenter: parent.verticalCenter
          theme: header.card
          size: Style.space(13)
          url: header.app.agentIconUrl(header.app.activeKind, header.card.isLight)
          glyph: header.app.scopeItems.find(s => s.id === header.app.activeKind)?.glyph ?? "󰍉"
          fontSize: Style.font.iconSmall
          color: header.card.selectedText
        }

        Text {
          anchors.verticalCenter: parent.verticalCenter
          textFormat: Text.PlainText
          text: header.app.nameOf(header.app.activeKind)
          color: header.card.selectedText
          font.family: header.card.uiFont
          font.pixelSize: Style.font.body
          font.weight: Font.DemiBold
        }

        // Drawn close mark stays optically centered in any font.
        Item {
          anchors.verticalCenter: parent.verticalCenter
          width: Style.space(10)
          height: Style.space(10)
          opacity: chipMouse.containsMouse ? 0.98 : 0.72

          Repeater {
            model: [45, -45]
            Rectangle {
              required property int modelData
              anchors.centerIn: parent
              width: Style.space(8.5)
              height: Math.max(1.4, Style.space(1.4))
              radius: height / 2
              color: header.card.selectedText
              rotation: modelData
              antialiasing: true
            }
          }
        }
      }

      MouseArea {
        id: chipMouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: {
          header.app.setKind("all")
          filterInput.forceActiveFocus()
        }
      }
    }
  }

  // Full editable TextInput: preserves native IME composition (preeditText) while supporting
  // mid-string caret movement, selection, paste, Ctrl+W word delete, and theme-styled caret.
  TextInput {
    id: filterInput
    anchors.left: leadingHeader.right
    anchors.leftMargin: Style.space(12)
    anchors.right: trailingHeader.left
    anchors.rightMargin: Style.space(10)
    anchors.verticalCenter: parent.verticalCenter
    focus: true
    clip: true
    selectByMouse: true
    readOnly: header.app.menu !== "" || header.app.shortcutsOpen
    color: header.card.foreground
    selectionColor: header.card.accent(0.32, 0.28)
    selectedTextColor: header.card.foreground
    horizontalAlignment: header.rtl ? TextInput.AlignRight : TextInput.AlignLeft
    font.family: header.card.uiFont
    font.pixelSize: Style.font.heading
    font.weight: Font.Normal

    Keys.priority: Keys.BeforeItem
    Keys.forwardTo: [header.card.keyCatcher]
    Keys.onPressed: function(event) {
      if (event.modifiers & (Qt.AltModifier | Qt.MetaModifier)) event.accepted = true
    }

    cursorDelegate: Rectangle {
      id: caret
      width: Math.max(2, Style.space(2))
      radius: width / 2
      color: header.card.selectedText
      visible: filterInput.activeFocus && !filterInput.readOnly && header.app.opened && !filterInput.selectedText

      SequentialAnimation on opacity {
        id: caretBlink
        loops: Animation.Infinite
        running: caret.visible && !Style.reduceMotion
        PauseAnimation { duration: Style.duration(520) }
        NumberAnimation { to: 0.15; duration: Style.duration(140); easing.type: Easing.OutCubic }
        PauseAnimation { duration: Style.duration(420) }
        NumberAnimation { to: 1.0; duration: Style.duration(100); easing.type: Easing.OutCubic }
      }

      Connections {
        target: filterInput
        function onCursorPositionChanged() {
          caret.opacity = 1.0
          if (caretBlink.running) caretBlink.restart()
        }
        function onTextChanged() {
          caret.opacity = 1.0
          if (caretBlink.running) caretBlink.restart()
        }
      }
    }

    onTextChanged: {
      // Flatten pasted multi-line/tab text cleanly into a single search query line.
      if (/[\r\n\t]/.test(text)) {
        const cleaned = text.replace(/[\r\n\t]+/g, " ")
        const pos = Math.min(cursorPosition, cleaned.length)
        text = cleaned
        cursorPosition = pos
        return
      }
      if (text !== header.app.filterText) header.app.setFilter(text)
    }
  }

  Text {
    anchors.fill: filterInput
    leftPadding: header.rtl ? 0 : Style.space(4)
    rightPadding: header.rtl ? Style.space(4) : 0
    verticalAlignment: Text.AlignVCenter
    horizontalAlignment: header.rtl ? Text.AlignRight : Text.AlignLeft
    visible: !header.app.filterText && !filterInput.preeditText
    textFormat: Text.PlainText
    text: header.app.activeKind === "all" ? header.strings.t("search.placeholder")
      : header.strings.t("search.placeholderScoped").arg(header.app.nameOf(header.app.activeKind))
    color: header.card.foreground
    opacity: header.card.mutedOpacity * 0.88
    font.family: header.card.uiFont
    font.pixelSize: Style.font.heading
    elide: header.card.elideEnd
  }

  Row {
    id: trailingHeader
    anchors.right: parent.right
    anchors.rightMargin: Style.space(14)
    anchors.verticalCenter: parent.verticalCenter
    spacing: Style.space(6)

    // Quiet clear button when a query is active (never interrupts keyboard flow).
    CornerRectangle {
      id: clearButton
      visible: header.app.filterText !== "" && header.app.tabSuggestion === ""
      anchors.verticalCenter: parent.verticalCenter
      width: header.pillHeight - Style.space(4)
      height: width
      radius: Math.min(header.card.cornerRadius, Style.space(6))
      color: clearMouse.containsMouse ? Style.hoverFillFor(header.card.foreground, header.card.selectedText) : "transparent"

      Behavior on color { ColorAnimation { duration: Style.duration(100) } }

      Item {
        anchors.centerIn: parent
        width: Style.space(10)
        height: Style.space(10)
        opacity: clearMouse.containsMouse ? 0.92 : header.card.mutedOpacity

        Repeater {
          model: [45, -45]
          Rectangle {
            required property int modelData
            anchors.centerIn: parent
            width: Style.space(9)
            height: Math.max(1.4, Style.space(1.4))
            radius: height / 2
            color: header.card.foreground
            rotation: modelData
            antialiasing: true
          }
        }
      }

      MouseArea {
        id: clearMouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: {
          header.app.setFilter("")
          filterInput.forceActiveFocus()
        }
      }
    }

    // Inline Tab completion chip (when 3+ chars match a scope or in-use agent).
    CornerRectangle {
      id: tabPill
      visible: header.app.tabSuggestion !== ""
      anchors.verticalCenter: parent.verticalCenter
      width: tabRow.implicitWidth + Style.space(14)
      height: header.pillHeight
      radius: Math.min(header.card.cornerRadius, Style.space(6))
      color: tabMouse.containsMouse ? header.card.accent(0.20, 0.18) : header.card.accent(0.12, 0.11)
      border.width: Style.normalBorderWidth
      border.color: header.card.accent(0.36, 0.30)

      Behavior on color { ColorAnimation { duration: Style.duration(100) } }

      Row {
        id: tabRow
        anchors.centerIn: parent
        spacing: Style.space(6)

        Keycap {
          anchors.verticalCenter: parent.verticalCenter
          theme: header.card
          label: "Tab"
          accented: true
          subtle: true
          compact: true
        }

        Text {
          anchors.verticalCenter: parent.verticalCenter
          textFormat: Text.PlainText
          text: header.strings.t("scope.tabSuggest")
            .arg(header.rtl ? "←" : "→")
            .arg(header.app.nameOf(header.app.tabSuggestion))
          color: header.card.selectedText
          font.family: header.card.uiFont
          font.pixelSize: Style.font.body
          font.weight: Font.DemiBold
        }
      }

      MouseArea {
        id: tabMouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: {
          header.app.acceptTabSuggestion()
          filterInput.forceActiveFocus()
        }
      }
    }

    // Scope Picker trigger button.
    CornerRectangle {
      id: scopeButton
      readonly property bool open: header.app.menu === "scopes"
      visible: header.app.tabSuggestion === ""
      anchors.verticalCenter: parent.verticalCenter
      width: scopeBtnRow.implicitWidth + Style.space(14)
      height: header.pillHeight
      radius: Math.min(header.card.cornerRadius, Style.space(6))
      color: scopeMouse.containsMouse || open
        ? Style.hoverFillFor(header.card.foreground, header.card.selectedText)
        : header.card.ink(0.05, 0.04)
      border.width: Style.normalBorderWidth
      border.color: open ? header.card.accent(0.42, 0.38) : header.card.hairlineColor

      Behavior on color { ColorAnimation { duration: Style.duration(100) } }

      Row {
        id: scopeBtnRow
        anchors.centerIn: parent
        spacing: Style.space(6)

        Text {
          anchors.verticalCenter: parent.verticalCenter
          textFormat: Text.PlainText
          text: header.strings.t(header.app.activeKind === "all" ? "scope.all" : "scope.scopesHint")
          color: scopeButton.open ? header.card.selectedText : header.card.foreground
          opacity: scopeButton.open ? 0.98 : 0.84
          font.family: header.card.uiFont
          font.pixelSize: Style.font.body
          font.weight: Font.Medium
        }

        KindIcon {
          anchors.verticalCenter: parent.verticalCenter
          theme: header.card
          size: Style.space(11)
          glyph: "󰅀"
          fontSize: Style.font.iconSmall
          color: scopeButton.open ? header.card.selectedText : header.card.foreground
          glyphOpacity: scopeButton.open ? 0.90 : header.card.mutedOpacity
        }

        Keycap {
          anchors.verticalCenter: parent.verticalCenter
          theme: header.card
          label: "⌃P"
          accented: scopeButton.open
          subtle: true
          compact: true
        }
      }

      MouseArea {
        id: scopeMouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: {
          header.app.toggleMenu("scopes")
          filterInput.forceActiveFocus()
        }
      }
    }

    // Refresh Index button optically height-matched to the scope pill.
    Button {
      anchors.verticalCenter: parent.verticalCenter
      width: header.pillHeight
      height: header.pillHeight
      radius: Math.min(header.card.cornerRadius, Style.space(6))
      enabled: !header.app.indexing
      iconText: "󰑓"
      iconSpinning: header.app.indexing
      iconSize: Style.font.icon
      horizontalPadding: 0
      verticalPadding: 0
      foreground: header.app.indexing
        ? header.card.selectedText
        : Util.alpha(header.card.foreground, header.card.mutedOpacity)
      accent: header.card.selectedText
      fontFamily: header.card.monoFont
      tooltipText: header.app.totalDocs > 0
        ? header.strings.t("action.reindexWithCount").arg(Commons.I18n.formatNumber(header.app.totalDocs))
        : header.strings.t("action.reindexTooltip")
      onClicked: {
        header.app.run("reindex")
        filterInput.forceActiveFocus()
      }
    }
  }

  Rectangle {
    width: parent.width
    height: Style.normalBorderWidth
    anchors.bottom: parent.bottom
    color: header.card.hairlineColor
  }
}
