import QtQuick
import qs.Commons
import qs.Ui

// An agent's SVG when it has one, else a font glyph.
Item {
  id: icon

  required property var theme
  property string url: ""
  property alias glyph: glyphItem.text
  property alias color: glyphItem.color
  property alias fontSize: glyphItem.fontSize
  property alias paintedSize: glyphItem.paintedSize
  property alias glyphOpacity: glyphItem.opacity
  property alias svgOpacity: image.opacity
  property real size: Style.space(16)

  width: size
  height: size

  Image {
    id: image
    anchors.fill: parent
    visible: icon.url !== ""
    source: icon.url
    sourceSize.width: Math.ceil(width * Screen.devicePixelRatio)
    sourceSize.height: Math.ceil(height * Screen.devicePixelRatio)
    fillMode: Image.PreserveAspectFit
    asynchronous: true
  }

  OpticalGlyph {
    id: glyphItem
    anchors.fill: parent
    visible: icon.url === ""
    fontFamily: icon.theme.monoFont
    fontSize: Style.font.icon
    paintedSize: fontSize
  }
}
