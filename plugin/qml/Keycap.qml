import QtQuick
import qs.Commons
import qs.Ui

// Tactile keyboard shortcut badge. Set `subtle: true` when nested inside a bordered pill/button
// so the card avoids double-border visual clutter on both rounded and sharp-corner themes.
CornerRectangle {
  id: keycap

  required property var theme
  property string label: ""
  property bool accented: false
  property bool subtle: false
  property bool compact: false

  implicitWidth: Math.max(Style.space(compact ? 18 : 20), text.implicitWidth + Style.space(compact ? 8 : 10))
  implicitHeight: Math.max(Style.space(compact ? 18 : 20), Style.font.caption + Style.space(compact ? 6 : 8))
  width: implicitWidth
  height: implicitHeight
  radius: Math.min(theme.cornerRadius, Style.space(4))
  color: accented
    ? (subtle ? theme.accent(0.16, 0.14) : theme.accent(0.20, 0.17))
    : (subtle ? theme.ink(0.08, 0.07) : theme.ink(0.085, 0.075))
  border.width: subtle ? 0 : Style.normalBorderWidth
  border.color: accented ? theme.accent(0.42, 0.36) : theme.ink(0.20, 0.17)

  Behavior on color { ColorAnimation { duration: Style.duration(100) } }

  Text {
    id: text
    anchors.centerIn: parent
    textFormat: Text.PlainText
    text: keycap.label
    color: keycap.accented ? keycap.theme.selectedText : keycap.theme.foreground
    opacity: keycap.accented ? 0.98 : keycap.theme.mutedOpacity
    font.family: keycap.theme.monoFont
    font.pixelSize: Style.font.caption
    font.weight: Font.Medium
  }
}
