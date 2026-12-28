import QtQuick
import qs.Commons

// Minimal, non-intrusive scroll position indicator for ListView and Flickable panes.
Item {
  id: bar

  required property var theme
  required property var target
  property real inset: Style.space(4)

  readonly property bool scrollable: target && target.contentHeight > target.height + 2
  readonly property real span: scrollable ? Math.max(Style.space(22), (target.height / target.contentHeight) * trackHeight) : 0
  readonly property real trackHeight: Math.max(1, height - inset * 2)
  readonly property real progress: scrollable
    ? Math.max(0, Math.min(1, (target.contentY - target.originY) / Math.max(1, target.contentHeight - target.height)))
    : 0

  width: Style.space(4)
  visible: scrollable
  opacity: target && (target.moving || target.flicking) ? 0.64 : 0.22

  Behavior on opacity { NumberAnimation { duration: Style.duration(160); easing.type: Easing.OutCubic } }

  Rectangle {
    anchors.horizontalCenter: parent.horizontalCenter
    y: bar.inset + bar.progress * Math.max(0, bar.trackHeight - height)
    width: Math.max(2, Style.space(2.5))
    height: bar.span
    radius: width / 2
    color: bar.theme.foreground
  }
}
