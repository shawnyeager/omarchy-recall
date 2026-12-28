import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// Semantic 3-tier status indicator for live agents:
//   waiting  — urgent tinted pill (Needs input / Approval needed)
//   running  — accent tinted pill (Running)
//   live     — quiet hollow dot + muted label (Live)
CornerRectangle {
  id: badge

  required property var theme
  property var item: null
  property bool compact: false

  readonly property string status: item?.liveStatus ?? ""
  readonly property bool isPill: status === "waiting" || status === "running"
  readonly property color tint: status === "waiting" ? Commons.Color.urgent
    : status === "running" ? theme.selectedText : Util.alpha(theme.foreground, theme.mutedOpacity)

  visible: status !== ""
  implicitWidth: row.implicitWidth + (isPill ? Style.space(compact ? 11 : 14) : 0)
  implicitHeight: isPill ? Math.max(Style.space(compact ? 18 : 22), row.implicitHeight + Style.space(compact ? 4 : 6)) : row.implicitHeight
  width: implicitWidth
  height: implicitHeight
  radius: Math.min(theme.cornerRadius, Style.space(compact ? 5 : 6))
  color: status === "waiting" ? Util.alpha(Commons.Color.urgent, theme.isLight ? 0.12 : 0.16)
    : status === "running" ? theme.accent(0.12, 0.13)
    : "transparent"
  border.width: isPill ? Style.normalBorderWidth : 0
  border.color: status === "waiting" ? Util.alpha(Commons.Color.urgent, theme.isLight ? 0.32 : 0.36)
    : status === "running" ? theme.accent(0.28, 0.28)
    : "transparent"

  Row {
    id: row
    anchors.centerIn: parent
    spacing: Style.space(5)

    Rectangle {
      anchors.verticalCenter: parent.verticalCenter
      width: Style.space(6)
      height: width
      radius: width / 2
      color: badge.status === "live" ? "transparent" : badge.tint
      border.width: badge.status === "live" ? Math.max(1, Style.normalBorderWidth) : 0
      border.color: badge.tint
    }

    Text {
      anchors.verticalCenter: parent.verticalCenter
      textFormat: Text.PlainText
      text: badge.item?.liveLabel ?? ""
      color: badge.tint
      font.family: badge.theme.uiFont
      font.pixelSize: Style.font.caption
      font.weight: badge.isPill ? Font.DemiBold : Font.Medium
    }
  }
}
