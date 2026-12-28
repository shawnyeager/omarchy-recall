import QtQuick
import QtQuick.Effects
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "RecallModel.js" as Model

// Left grouped result list with WCAG-calibrated contrast, safe query match highlighting,
// live status badges, scroll position indicator, and gradient/texture-safe edge fades.
Item {
  id: pane

  required property var card
  readonly property var app: card.app
  readonly property alias listView: resultList
  readonly property bool rtl: Commons.I18n.rightToLeft
  readonly property var counts: Model.sectionCounts(app.displayRows)
  readonly property bool hasQuery: app.filterText.trim() !== ""

  clip: true

  ListView {
    id: resultList
    anchors.fill: parent
    anchors.leftMargin: Style.space(10)
    anchors.rightMargin: Style.space(10)
    anchors.topMargin: Style.space(6)
    anchors.bottomMargin: Style.space(6)
    model: pane.app.displayRows
    clip: true
    spacing: Style.space(2)
    boundsBehavior: Flickable.StopAtBounds
    layer.enabled: scrollMask.active
    layer.effect: MultiEffect {
      maskEnabled: true
      maskSource: scrollMask
      maskThresholdMin: 0.5
      maskSpreadAtMin: 1.0
    }

    WheelHandler {
      acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
      target: null
      onWheel: function(event) {
        pane.card.pointerMoveGate.reset()
        Util.wheelScroll(resultList, event, pane.card.rowHeight * 3)
      }
    }

    section.property: "section"
    section.delegate: Item {
      id: secItem
      required property string section
      readonly property int itemCount: pane.counts[section] ?? 0

      width: ListView.view ? ListView.view.width : 0
      height: section ? Math.max(Style.space(26), Style.font.bodySmall + Style.space(15)) : 0
      visible: section !== ""

      Text {
        anchors.left: parent.left
        anchors.leftMargin: Style.space(10)
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Style.space(4)
        textFormat: Text.PlainText
        text: secItem.section
        color: pane.card.foreground
        opacity: pane.card.subtleOpacity
        font.family: pane.card.uiFont
        font.pixelSize: Style.font.caption
        font.weight: Font.DemiBold
        font.letterSpacing: 0.45
      }

      Text {
        visible: secItem.itemCount > 1
        anchors.right: parent.right
        anchors.rightMargin: Style.space(10)
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Style.space(4)
        textFormat: Text.PlainText
        text: Commons.I18n.formatNumber(secItem.itemCount)
        color: pane.card.foreground
        opacity: pane.card.subtleOpacity * 0.85
        font.family: pane.card.monoFont
        font.pixelSize: Style.font.caption
      }
    }

    delegate: BorderSurface {
      id: row
      required property int index
      required property var modelData
      readonly property bool selected: index === pane.app.selectedIndex

      width: ListView.view ? ListView.view.width : 0
      height: pane.card.rowHeight
      radius: Math.min(pane.card.cornerRadius, Style.space(8))
      color: selected ? pane.card.selectedBackground : "transparent"
      fillGradient: selected ? Commons.Color.menu.selectedBackgroundGradient : null
      borderSpec: selected ? pane.card.selectedBorderSpec : Border.none()

      CornerRectangle {
        id: iconTile
        width: Style.space(30)
        height: Style.space(30)
        radius: Math.min(pane.card.cornerRadius, Style.space(7))
        anchors.left: parent.left
        anchors.leftMargin: Border.left(pane.card.selectedBorderSpec) + Style.space(9)
        anchors.verticalCenter: parent.verticalCenter
        color: row.selected ? pane.card.accent(0.18, 0.16) : pane.card.tileFill

        KindIcon {
          anchors.centerIn: parent
          theme: pane.card
          url: pane.app.agentIconUrl(row.modelData.kind, row.selected ? pane.card.isSelectionLight : pane.card.isLight)
          glyph: pane.app.rowGlyph(row.modelData)
          color: row.selected ? pane.card.selectedText : Util.alpha(pane.card.foreground, 0.82)
          svgOpacity: row.selected ? 1.0 : 0.90
        }
      }

      Column {
        anchors.left: iconTile.right
        anchors.leftMargin: Style.space(11)
        anchors.right: parent.right
        anchors.rightMargin: Border.right(pane.card.selectedBorderSpec) + Style.space(10)
        anchors.verticalCenter: parent.verticalCenter
        spacing: Style.space(2)

        Text {
          width: parent.width
          textFormat: pane.hasQuery ? Text.StyledText : Text.PlainText
          text: pane.hasQuery
            ? Model.highlightInline(row.modelData.title, pane.app.filterText, pane.card.selectedText, row.selected)
            : row.modelData.title
          color: row.selected ? pane.card.selectedText : pane.card.foreground
          font.family: pane.card.uiFont
          font.pixelSize: Style.font.title
          font.weight: row.selected ? Font.DemiBold : Font.Medium
          horizontalAlignment: pane.rtl ? Text.AlignRight : Text.AlignLeft
          elide: pane.card.elideEnd
        }

        Item {
          width: parent.width
          height: Math.max(subtitle.implicitHeight, trailing.implicitHeight)

          Text {
            id: subtitle
            anchors.left: parent.left
            anchors.right: trailing.left
            anchors.rightMargin: trailing.width > 0 ? Style.space(8) : 0
            anchors.verticalCenter: parent.verticalCenter
            textFormat: pane.hasQuery ? Text.StyledText : Text.PlainText
            text: pane.hasQuery
              ? Model.highlightInline(row.modelData.subtitle, pane.app.filterText, pane.card.selectedText, row.selected)
              : row.modelData.subtitle
            color: pane.card.foreground
            opacity: row.selected ? (pane.card.isLight ? 0.84 : 0.82) : pane.card.mutedOpacity
            font.family: pane.card.uiFont
            font.pixelSize: Style.font.bodySmall
            horizontalAlignment: pane.rtl ? Text.AlignRight : Text.AlignLeft
            elide: row.modelData.kind === "file" ? Text.ElideLeft : Text.ElideMiddle
          }

          Row {
            id: trailing
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter

            LiveBadge {
              id: liveBadge
              theme: pane.card
              item: row.modelData
              compact: true
            }

            Text {
              visible: !liveBadge.visible && text !== ""
              textFormat: Text.PlainText
              text: pane.app.formatAge(row.modelData.ts_sec, "")
              color: pane.card.foreground
              opacity: row.selected ? (pane.card.isLight ? 0.78 : 0.74) : pane.card.subtleOpacity
              font.family: pane.card.monoFont
              font.pixelSize: Style.font.caption
            }
          }
        }
      }

      MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        // The gate ignores rows that scroll under a pointer that is not moving.
        function hover(point) {
          if (!pane.app.menu && !pane.app.shortcutsOpen && pane.card.pointerMoveGate.moved(row, point)) {
            pane.app.select(row.index)
          }
        }
        onEntered: hover({ x: mouseX, y: mouseY })
        onPositionChanged: function(mouse) { hover(mouse) }
        onClicked: {
          pane.app.menu = ""
          pane.app.select(row.index)
          pane.card.searchInput.forceActiveFocus()
        }
        onDoubleClicked: pane.app.run("activate")
      }
    }
  }

  ScrollIndicator {
    theme: pane.card
    target: resultList
    anchors.top: resultList.top
    anchors.bottom: resultList.bottom
    anchors.right: parent.right
    anchors.rightMargin: Style.space(2)
  }

  // Over a gradient or textured background the list is masked instead, as a fade needs one solid color.
  Rectangle {
    id: scrollMask
    readonly property bool active: (!!Commons.Color.menu.backgroundGradient || !!Border.texture("menu"))
      && resultList.contentHeight > resultList.height
    readonly property real edge: height > 0 ? topFade.height / height : 0
    anchors.fill: resultList
    visible: false
    layer.enabled: active
    gradient: Gradient {
      GradientStop { position: 0; color: Qt.rgba(1, 1, 1, 1 - topFade.opacity) }
      GradientStop { position: scrollMask.edge; color: "white" }
      GradientStop { position: 1 - scrollMask.edge; color: "white" }
      GradientStop { position: 1; color: Qt.rgba(1, 1, 1, 1 - bottomFade.opacity) }
    }
  }

  Rectangle {
    id: topFade
    visible: !scrollMask.active
    anchors.left: resultList.left
    anchors.right: resultList.right
    anchors.top: resultList.top
    height: Style.space(24)
    opacity: Math.max(0, Math.min(1, (resultList.contentY - resultList.originY) / height))
    gradient: Gradient {
      GradientStop { position: 0; color: pane.card.background }
      GradientStop { position: 1; color: Util.alpha(pane.card.background, 0) }
    }
  }

  Rectangle {
    id: bottomFade
    visible: !scrollMask.active
    anchors.left: resultList.left
    anchors.right: resultList.right
    anchors.bottom: resultList.bottom
    height: Style.space(28)
    opacity: Math.max(0, Math.min(1, (resultList.originY + resultList.contentHeight - resultList.height - resultList.contentY) / height))
    gradient: Gradient {
      GradientStop { position: 0; color: Util.alpha(pane.card.background, 0) }
      GradientStop { position: 1; color: pane.card.background }
    }
  }
}
