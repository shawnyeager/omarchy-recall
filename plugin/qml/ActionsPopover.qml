import QtQuick
import qs.Commons
import qs.Ui

// Floating Raycast-style Actions Menu popover (Ctrl+K or footer Actions button).
// Tracks active highlight by action ID so live updates cannot shift highlight to the wrong action.
BorderSurface {
  id: popover

  required property var card
  required property var controller
  required property var focusTarget

  visible: controller.actionsMenuOpen
  z: 40
  width: Style.space(264)
  height: actionsPopCol.implicitHeight + Style.space(14)
  shadowSection: "menu"
  radius: Math.min(card.cornerRadius, Style.space(8))
  color: card.popoverSurface
  borderSpec: Border.flat(Util.alpha(card.foreground, card.isLight ? 0.18 : 0.16), Math.max(1, Style.normalBorderWidth))
  padding: 0

  MouseArea { anchors.fill: parent; onClicked: {} }

  Column {
    id: actionsPopCol
    anchors.left: parent.left
    anchors.right: parent.right
    anchors.top: parent.top
    anchors.margins: Style.space(7)
    spacing: Style.space(2)

    Repeater {
      model: popover.controller.actionMenuItems

      delegate: Item {
        id: aWrap
        required property int index
        required property var modelData
        readonly property bool hot: String(modelData.id) === popover.controller.popoverActionId

        width: actionsPopCol.width
        height: (modelData.dividerBefore ? Style.space(9) : 0) + Math.max(Style.space(34), Style.font.body + Style.space(18))

        Rectangle {
          visible: Boolean(aWrap.modelData.dividerBefore)
          anchors.left: parent.left
          anchors.right: parent.right
          anchors.leftMargin: Style.space(6)
          anchors.rightMargin: Style.space(6)
          anchors.top: parent.top
          anchors.topMargin: Style.space(4)
          height: Style.normalBorderWidth
          color: popover.card.hairlineColor
        }

        BorderSurface {
          anchors.left: parent.left
          anchors.right: parent.right
          anchors.bottom: parent.bottom
          height: Math.max(Style.space(34), Style.font.body + Style.space(18))
          radius: Math.min(popover.card.cornerRadius, Style.space(6))
          color: aWrap.hot ? popover.card.selectedBackground : "transparent"
          borderSpec: aWrap.hot ? popover.card.selectedBorderSpec : Border.none()

          Row {
            anchors.left: parent.left
            anchors.leftMargin: Style.space(9)
            anchors.verticalCenter: parent.verticalCenter
            spacing: Style.space(9)

            OpticalGlyph {
              width: Style.space(15)
              height: Style.space(15)
              anchors.verticalCenter: parent.verticalCenter
              text: String(aWrap.modelData.icon || "")
              fontFamily: popover.card.monoFont
              fontSize: Style.font.iconSmall
              paintedSize: Style.font.iconSmall
              color: aWrap.hot ? popover.card.selectedText : Util.alpha(popover.card.foreground, 0.72)
            }

            Text {
              textFormat: Text.PlainText
              anchors.verticalCenter: parent.verticalCenter
              text: String(aWrap.modelData.label || "")
              color: aWrap.hot ? popover.card.selectedText : popover.card.foreground
              font.family: popover.card.uiFont
              font.pixelSize: Style.font.body
              font.weight: aWrap.hot ? Font.DemiBold : Font.Normal
            }
          }

          CornerRectangle {
            visible: Boolean(aWrap.modelData.shortcut)
            anchors.right: parent.right
            anchors.rightMargin: Style.space(9)
            anchors.verticalCenter: parent.verticalCenter
            implicitWidth: Math.max(Style.space(20), akTxt.implicitWidth + Style.space(10))
            implicitHeight: Math.max(Style.space(20), Style.font.caption + Style.space(8))
            width: implicitWidth
            height: implicitHeight
            radius: Math.min(popover.card.cornerRadius, Style.space(4))
            color: aWrap.hot
              ? Util.alpha(popover.card.selectedText, popover.card.isLight ? 0.18 : 0.16)
              : popover.card.keycapFill
            border.width: Style.normalBorderWidth
            border.color: aWrap.hot
              ? Util.alpha(popover.card.selectedText, popover.card.isLight ? 0.36 : 0.32)
              : popover.card.keycapBorder

            Text {
              id: akTxt
              textFormat: Text.PlainText
              anchors.centerIn: parent
              text: String(aWrap.modelData.shortcut || "")
              color: aWrap.hot ? popover.card.selectedText : popover.card.foreground
              opacity: aWrap.hot ? 0.95 : (popover.card.isLight ? 0.72 : 0.66)
              font.family: popover.card.monoFont
              font.pixelSize: Style.font.caption
              font.weight: Font.Medium
            }
          }

          MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onEntered: popover.controller.popoverActionId = String(aWrap.modelData.id)
            onClicked: {
              popover.controller.executeActionById(String(aWrap.modelData.id))
              popover.focusTarget.forceActiveFocus()
            }
          }
        }
      }
    }
  }
}
