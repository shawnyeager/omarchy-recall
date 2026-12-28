import QtQuick
import qs.Commons
import qs.Ui

CornerRectangle {
  id: keycap

  required property var theme
  property string label: ""
  property bool accented: false

  implicitWidth: Math.max(Style.space(20), text.implicitWidth + Style.space(10))
  implicitHeight: Math.max(Style.space(20), Style.font.caption + Style.space(8))
  width: implicitWidth
  height: implicitHeight
  radius: Math.min(theme.cornerRadius, Style.space(4))
  color: accented ? theme.accent(0.18, 0.16) : theme.ink(0.075, 0.065)
  border.width: Style.normalBorderWidth
  border.color: accented ? theme.accent(0.36, 0.32) : theme.ink(0.17, 0.14)

  Text {
    id: text
    anchors.centerIn: parent
    textFormat: Text.PlainText
    text: keycap.label
    color: keycap.accented ? keycap.theme.selectedText : keycap.theme.foreground
    opacity: keycap.accented ? 0.95 : (keycap.theme.isLight ? 0.72 : 0.66)
    font.family: keycap.theme.monoFont
    font.pixelSize: Style.font.caption
    font.weight: Font.Medium
  }
}
