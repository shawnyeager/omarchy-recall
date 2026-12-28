import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// Scannable 4-chunk keyboard shortcut reference sheet (Ctrl+/ or F1).
Item {
  id: sheet

  required property var card
  readonly property var app: card.app
  readonly property var strings: card.strings
  readonly property bool isOpen: app.shortcutsOpen

  anchors.fill: parent
  anchors.topMargin: card.contentTopInset
  anchors.rightMargin: card.contentRightInset
  anchors.bottomMargin: card.contentBottomInset
  anchors.leftMargin: card.contentLeftInset
  visible: opacity > 0
  opacity: isOpen ? 1 : 0
  z: 50

  Behavior on opacity {
    NumberAnimation { duration: Style.duration(sheet.isOpen ? 120 : 80); easing.type: Easing.OutCubic }
  }

  // Soft scrim over the card interior; clicking dismisses the sheet.
  Rectangle {
    anchors.fill: parent
    radius: Math.max(0, card.cornerRadius - 1)
    color: Util.alpha(card.background, card.isLight ? 0.78 : 0.76)

    MouseArea {
      anchors.fill: parent
      onClicked: {
        sheet.app.shortcutsOpen = false
        sheet.card.searchInput.forceActiveFocus()
      }
    }
  }

  component GroupCard: Column {
    property string heading: ""
    property var entries: []
    spacing: Style.space(8)

    Text {
      width: parent.width
      textFormat: Text.PlainText
      text: parent.heading
      color: sheet.card.selectedText
      font.family: sheet.card.uiFont
      font.pixelSize: Style.font.caption
      font.weight: Font.DemiBold
      font.letterSpacing: 0.4
      horizontalAlignment: Commons.I18n.rightToLeft ? Text.AlignRight : Text.AlignLeft
    }

    Repeater {
      model: parent.entries

      Item {
        required property var modelData
        width: parent.width
        height: Math.max(Style.space(24), rowKeys.implicitHeight)

        Text {
          anchors.left: parent.left
          anchors.right: rowKeys.left
          anchors.rightMargin: Style.space(10)
          anchors.verticalCenter: parent.verticalCenter
          textFormat: Text.PlainText
          text: parent.modelData.label
          color: sheet.card.foreground
          opacity: 0.90
          font.family: sheet.card.uiFont
          font.pixelSize: Style.font.bodySmall
          horizontalAlignment: Commons.I18n.rightToLeft ? Text.AlignRight : Text.AlignLeft
          elide: sheet.card.elideEnd
        }

        Row {
          id: rowKeys
          anchors.right: parent.right
          anchors.verticalCenter: parent.verticalCenter
          spacing: Style.space(4)

          Repeater {
            model: parent.parent.modelData.keys
            Keycap {
              required property string modelData
              theme: sheet.card
              label: modelData
              compact: true
            }
          }
        }
      }
    }
  }

  BorderSurface {
    id: dialog
    anchors.centerIn: parent
    width: Math.min(parent.width - Style.space(48), Style.space(680))
    height: Math.min(parent.height - Style.space(40), inner.implicitHeight + Style.space(32))
    scale: sheet.isOpen ? 1 : 0.97
    shadowSection: "menu"
    radius: Math.min(card.cornerRadius, Style.space(8))
    color: card.elevatedSurface
    borderSpec: Border.flat(card.ink(0.22, 0.20), Math.max(1, Style.normalBorderWidth))
    padding: 0

    Behavior on scale {
      NumberAnimation { duration: Style.duration(120); easing.type: Easing.Bezier; easing.bezierCurve: Style.easeOut }
    }

    MouseArea { anchors.fill: parent }

    Column {
      id: inner
      anchors.left: parent.left
      anchors.right: parent.right
      anchors.top: parent.top
      anchors.margins: Style.space(18)
      spacing: Style.space(14)

      Item {
        width: parent.width
        height: Math.max(Style.space(24), titleLabel.implicitHeight)

        Text {
          id: titleLabel
          anchors.left: parent.left
          anchors.verticalCenter: parent.verticalCenter
          textFormat: Text.PlainText
          text: sheet.strings.t("shortcuts.title")
          color: sheet.card.foreground
          font.family: sheet.card.uiFont
          font.pixelSize: Style.font.title
          font.weight: Font.DemiBold
        }

        Item {
          anchors.right: parent.right
          anchors.verticalCenter: parent.verticalCenter
          width: closeRow.implicitWidth
          height: Math.max(Style.space(22), closeRow.implicitHeight)

          Row {
            id: closeRow
            anchors.centerIn: parent
            spacing: Style.space(6)

            Keycap {
              anchors.verticalCenter: parent.verticalCenter
              theme: sheet.card
              label: "Esc"
              compact: true
            }

            Text {
              anchors.verticalCenter: parent.verticalCenter
              textFormat: Text.PlainText
              text: sheet.strings.t("shortcuts.close")
              color: sheet.card.foreground
              opacity: closeMouse.containsMouse ? 0.96 : sheet.card.mutedOpacity
              font.family: sheet.card.uiFont
              font.pixelSize: Style.font.bodySmall
            }
          }

          MouseArea {
            id: closeMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
              sheet.app.shortcutsOpen = false
              sheet.card.searchInput.forceActiveFocus()
            }
          }
        }
      }

      Rectangle {
        width: parent.width
        height: Style.normalBorderWidth
        color: sheet.card.hairlineColor
      }

      Grid {
        width: parent.width
        columns: sheet.card.width < Style.space(640) ? 1 : 2
        columnSpacing: Style.space(26)
        rowSpacing: Style.space(18)
        readonly property real colWidth: columns === 1 ? width : Math.floor((width - columnSpacing) / 2)

        GroupCard {
          width: parent.colWidth
          heading: sheet.strings.t("shortcuts.group.navigate")
          entries: [
            { label: sheet.strings.t("shortcuts.move"), keys: ["↑↓", "Alt P/N"] },
            { label: sheet.strings.t("shortcuts.sections"), keys: ["⌃↑", "⌃↓"] },
            { label: sheet.strings.t("shortcuts.page"), keys: ["PgUp", "PgDn"] },
            { label: sheet.strings.t("shortcuts.firstLast"), keys: ["Home", "End"] }
          ]
        }

        GroupCard {
          width: parent.colWidth
          heading: sheet.strings.t("shortcuts.group.scopes")
          entries: [
            { label: sheet.strings.t("shortcuts.cycleScope"), keys: ["Tab", "⇧Tab"] },
            { label: sheet.strings.t("shortcuts.scopePicker"), keys: ["⌃P"] },
            { label: sheet.strings.t("shortcuts.coreScopes"), keys: ["⌃1–5"] },
            { label: sheet.strings.t("shortcuts.inlinePrefix"), keys: ["files:", "claude:"] }
          ]
        }

        GroupCard {
          width: parent.colWidth
          heading: sheet.strings.t("shortcuts.group.preview")
          entries: [
            { label: sheet.strings.t("shortcuts.scrollPreview"), keys: ["Alt ↑↓", "Alt J/K"] },
            { label: sheet.strings.t("shortcuts.pagePreview"), keys: ["Alt PgUp/Dn"] },
            { label: sheet.strings.t("shortcuts.nextMatch"), keys: ["⌃G", "⌃⇧G"] }
          ]
        }

        GroupCard {
          width: parent.colWidth
          heading: sheet.strings.t("shortcuts.group.actions")
          entries: [
            { label: sheet.strings.t("shortcuts.primary"), keys: ["↵"] },
            { label: sheet.strings.t("shortcuts.copy"), keys: ["⇧↵", "⌃C"] },
            { label: sheet.strings.t("shortcuts.terminal"), keys: ["⌃O"] },
            { label: sheet.strings.t("shortcuts.files"), keys: ["⌃F"] },
            { label: sheet.strings.t("shortcuts.actionsMenu"), keys: ["⌃K"] },
            { label: sheet.strings.t("shortcuts.refresh"), keys: ["⌃R", "⌃⇧R"] }
          ]
        }
      }
    }
  }
}
