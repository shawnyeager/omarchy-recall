import QtQuick
import QtQuick.Controls
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// Contextual footer bar: non-redundant keyboard hints on the left, live indexing/refresh feedback,
// and Primary CTA + Actions menu + Shortcuts sheet trigger on the right.
Rectangle {
  id: footer

  required property var card
  property bool previewCanScroll: false
  readonly property var app: card.app
  readonly property var strings: card.strings
  readonly property var hit: app.currentHit
  readonly property bool rtl: Commons.I18n.rightToLeft
  readonly property string statusLine: app.indexing ? strings.t("status.indexing") : app.statusToast

  height: card.footerHeight
  color: card.ink(0.03, 0.02)

  component Cue: Item {
    id: cue
    property alias keyLabel: cueKey.label
    property alias text: cueText.text
    property alias textVisible: cueText.visible
    property bool active: false
    signal clicked()

    anchors.verticalCenter: parent.verticalCenter
    width: cueRow.implicitWidth
    height: Math.max(Style.space(24), cueKey.height)

    Row {
      id: cueRow
      anchors.centerIn: parent
      spacing: Style.space(6)

      Keycap {
        id: cueKey
        anchors.verticalCenter: parent.verticalCenter
        theme: footer.card
        accented: cue.active
        compact: true
      }

      Text {
        id: cueText
        anchors.verticalCenter: parent.verticalCenter
        textFormat: Text.PlainText
        color: cue.active ? footer.card.selectedText : footer.card.foreground
        opacity: cueMouse.containsMouse || cue.active ? 0.94 : footer.card.mutedOpacity
        font.family: footer.card.uiFont
        font.pixelSize: Style.font.bodySmall
        font.weight: cue.active ? Font.Medium : Font.Normal
      }
    }

    MouseArea {
      id: cueMouse
      anchors.fill: parent
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onClicked: {
        cue.clicked()
        footer.card.searchInput.forceActiveFocus()
      }
    }
  }

  // Top hairline border.
  Rectangle {
    width: parent.width
    height: Style.normalBorderWidth
    color: footer.card.hairlineColor
  }

  // ---- Left contextual keyboard cues (no duplication of header's Ctrl+P) --
  Row {
    anchors.left: parent.left
    anchors.leftMargin: Style.space(18)
    anchors.verticalCenter: parent.verticalCenter
    spacing: Style.space(14)

    Cue {
      keyLabel: "Tab"
      active: footer.app.tabSuggestion !== ""
      text: active
        ? footer.strings.t("scope.tabSuggest").arg(footer.rtl ? "←" : "→").arg(footer.app.nameOf(footer.app.tabSuggestion))
        : footer.app.nameOf(footer.app.nextScope)
      onClicked: footer.app.acceptTabSuggestion()
    }

    Cue {
      visible: footer.app.activeKind !== "all"
      keyLabel: "⌫"
      text: footer.strings.t("scope.all")
      onClicked: footer.app.setKind("all")
    }

    Cue {
      visible: !footer.card.compactFooter && footer.previewCanScroll
        && footer.app.tabSuggestion === "" && footer.statusLine === ""
      keyLabel: "Alt ↑↓"
      text: footer.strings.t("preview.scrollHint")
      onClicked: footer.card.scrollPreview(Style.space(120))
    }

    // Transient refresh/indexing feedback.
    Row {
      visible: footer.statusLine !== ""
      anchors.verticalCenter: parent.verticalCenter
      spacing: Style.space(6)

      Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        width: Style.space(6)
        height: width
        radius: width / 2
        color: footer.card.selectedText
      }

      Text {
        anchors.verticalCenter: parent.verticalCenter
        textFormat: Text.PlainText
        text: footer.statusLine
        color: footer.card.selectedText
        font.family: footer.card.uiFont
        font.pixelSize: Style.font.bodySmall
        font.weight: Font.Medium
      }
    }
  }

  // ---- Right action cluster -----------------------------------------------
  Row {
    anchors.right: parent.right
    anchors.rightMargin: Style.space(14)
    anchors.verticalCenter: parent.verticalCenter
    spacing: Style.space(8)

    BorderSurface {
      visible: footer.hit !== null
      anchors.verticalCenter: parent.verticalCenter
      implicitWidth: primaryRow.implicitWidth + Style.space(16) + Border.left(borderSpec) + Border.right(borderSpec)
      implicitHeight: Math.max(Style.space(28), primaryRow.implicitHeight + Style.space(8))
      radius: Math.min(footer.card.cornerRadius, Style.space(6))
      color: primaryMouse.pressed ? Style.pressedFillFor(footer.card.selectedText, footer.card.selectedText)
        : primaryMouse.containsMouse ? footer.card.accent(0.24, 0.22) : footer.card.selectedBackground
      fillGradient: primaryMouse.containsMouse ? null : Commons.Color.menu.selectedBackgroundGradient
      borderSpec: Border.top(footer.card.selectedBorderSpec) > 0
        ? footer.card.selectedBorderSpec
        : Border.flat(footer.card.accent(0.34, 0.30), Style.normalBorderWidth)
      scale: primaryMouse.pressed ? 0.97 : 1

      Behavior on color { ColorAnimation { duration: Style.duration(100) } }
      Behavior on scale {
        NumberAnimation { duration: Style.duration(140); easing.type: Easing.Bezier; easing.bezierCurve: Style.easeOut }
      }

      Row {
        id: primaryRow
        anchors.centerIn: parent
        spacing: Style.space(7)

        Text {
          anchors.verticalCenter: parent.verticalCenter
          textFormat: Text.PlainText
          text: footer.app.primaryAction(footer.hit).label
          color: footer.card.selectedText
          font.family: footer.card.uiFont
          font.pixelSize: Style.font.body
          font.weight: Font.DemiBold
        }

        Keycap {
          anchors.verticalCenter: parent.verticalCenter
          theme: footer.card
          label: "↵"
          accented: true
          subtle: true
          compact: true
        }
      }

      MouseArea {
        id: primaryMouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: footer.app.run("activate")
      }
    }

    Rectangle {
      visible: footer.hit !== null
      anchors.verticalCenter: parent.verticalCenter
      width: Style.normalBorderWidth
      height: Style.space(16)
      color: footer.card.hairlineColor
    }

    CornerRectangle {
      id: actionsButton
      readonly property bool open: footer.app.menu === "actions"
      visible: footer.hit !== null
      anchors.verticalCenter: parent.verticalCenter
      width: actionsRow.implicitWidth + Style.space(14)
      height: Math.max(Style.space(28), Style.font.body + Style.space(12))
      radius: Math.min(footer.card.cornerRadius, Style.space(6))
      color: actionsMouse.containsMouse || open
        ? Style.hoverFillFor(footer.card.foreground, footer.card.selectedText) : "transparent"
      border.width: open ? Style.normalBorderWidth : 0
      border.color: footer.card.accent(0.38, 0.36)

      Behavior on color { ColorAnimation { duration: Style.duration(100) } }

      Row {
        id: actionsRow
        anchors.centerIn: parent
        spacing: Style.space(6)

        Text {
          anchors.verticalCenter: parent.verticalCenter
          textFormat: Text.PlainText
          text: footer.strings.t("action.actions")
          color: actionsButton.open ? footer.card.selectedText : footer.card.foreground
          opacity: actionsButton.open ? 1.0 : 0.84
          font.family: footer.card.uiFont
          font.pixelSize: Style.font.body
          font.weight: Font.Medium
        }

        Keycap {
          anchors.verticalCenter: parent.verticalCenter
          theme: footer.card
          label: "⌃K"
          accented: actionsButton.open
          subtle: true
          compact: true
        }
      }

      MouseArea {
        id: actionsMouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: {
          footer.app.toggleMenu("actions")
          footer.card.searchInput.forceActiveFocus()
        }
      }
    }

    // Keyboard Shortcuts / Help trigger (Ctrl+/ or F1), matching Actions ^K grammar.
    CornerRectangle {
      id: helpButton
      readonly property bool open: footer.app.shortcutsOpen
      readonly property var tooltipBorderSpec: Border.surfaceSpec("tooltip", "border", Commons.Color.tooltip.border, Math.max(1, Style.normalBorderWidth))
      anchors.verticalCenter: parent.verticalCenter
      width: helpRow.implicitWidth + Style.space(12)
      height: Math.max(Style.space(28), Style.font.body + Style.space(12))
      radius: Math.min(footer.card.cornerRadius, Style.space(6))
      color: helpMouse.containsMouse || open
        ? Style.hoverFillFor(footer.card.foreground, footer.card.selectedText) : "transparent"
      border.width: open ? Style.normalBorderWidth : 0
      border.color: footer.card.accent(0.38, 0.36)

      Behavior on color { ColorAnimation { duration: Style.duration(100) } }

      Row {
        id: helpRow
        anchors.centerIn: parent
        spacing: Style.space(6)

        Text {
          anchors.verticalCenter: parent.verticalCenter
          textFormat: Text.PlainText
          text: footer.card.compactFooter ? "?" : footer.strings.t("action.help")
          color: helpButton.open ? footer.card.selectedText : footer.card.foreground
          opacity: helpButton.open || helpMouse.containsMouse ? 0.96 : footer.card.mutedOpacity
          font.family: footer.card.uiFont
          font.pixelSize: Style.font.body
          font.weight: Font.Medium
        }

        Keycap {
          anchors.verticalCenter: parent.verticalCenter
          theme: footer.card
          label: "⌃/"
          accented: helpButton.open || helpMouse.containsMouse
          subtle: true
          compact: true
        }
      }

      ToolTip {
        visible: helpMouse.containsMouse
        text: footer.strings.t("action.shortcutsTooltip")
        delay: 350
        padding: 0
        background: BorderSurface {
          shadowSection: "tooltip"
          color: Commons.Color.tooltip.background
          borderSpec: helpButton.tooltipBorderSpec
          radius: 0
        }
        contentItem: Text {
          textFormat: Text.PlainText
          text: footer.strings.t("action.shortcutsTooltip")
          color: Commons.Color.tooltip.text
          font.family: footer.card.uiFont
          font.pixelSize: Style.font.bodySmall
          leftPadding: Border.left(helpButton.tooltipBorderSpec) + Style.spacing.controlPaddingX
          rightPadding: Border.right(helpButton.tooltipBorderSpec) + Style.spacing.controlPaddingX
          topPadding: Border.top(helpButton.tooltipBorderSpec) + Style.spacing.controlPaddingY
          bottomPadding: Border.bottom(helpButton.tooltipBorderSpec) + Style.spacing.controlPaddingY
        }
      }

      MouseArea {
        id: helpMouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: {
          footer.app.toggleShortcuts()
          footer.card.searchInput.forceActiveFocus()
        }
      }
    }
  }
}
