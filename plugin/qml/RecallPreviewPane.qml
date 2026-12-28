import QtQuick
import QtQuick.Effects
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "RecallModel.js" as Model

// Right Quick Look preview pane: identity bar, framed multi-turn conversation threads,
// line-numbered code viewer with match highlighting & jumping, live directory listing,
// framed image preview, and top/bottom scroll fades + position bar.
Rectangle {
  id: pane

  required property var card
  readonly property var app: card.app
  readonly property var strings: card.strings
  readonly property var hit: app.currentHit
  readonly property bool rtl: Commons.I18n.rightToLeft
  readonly property color surfaceColor: Qt.tint(card.background, card.subtleTint)
  readonly property bool hasQuery: app.filterText.trim() !== ""
  readonly property bool showLineNumbers: app.previewIsCode && hit?.proto === "file"
  readonly property var allCodeLines: app.previewIsCode ? app.previewBody.split(/\r?\n/) : []
  readonly property var codeLines: allCodeLines.length > 300 ? allCodeLines.slice(0, 300) : allCodeLines
  readonly property var dirListing: app.previewIsDirList ? Model.parseDirEntries(app.previewText, 60) : ({ entries: [], overflow: 0, total: 0 })
  readonly property int activeMatchOffset: app.previewMatchCount > 0
    ? app.previewMatchOffsets[Math.max(0, Math.min(app.previewMatchIndex, app.previewMatchCount - 1))]
    : -1
  readonly property int activeMatchLine: activeMatchOffset >= 0 ? Model.lineIndexAtOffset(app.previewBody, activeMatchOffset) : -1
  readonly property real activeFlickHeight: app.previewIsCode ? codeFlick.height : app.previewIsDirList ? dirFlick.height : proseFlick.height
  readonly property bool canScroll: {
    if (app.currentIsImage || app.previewNotice) return false
    const flick = activeFlickable()
    return !!flick && flick.contentHeight > flick.height + 4
  }

  color: card.subtleTint
  clip: true

  function activeFlickable() {
    if (app.previewIsCode) return codeFlick
    if (app.previewIsDirList) return dirFlick
    return proseFlick
  }

  function scrollBy(delta) {
    const flick = activeFlickable()
    if (!flick) return
    flick.contentY = Math.max(0, Math.min(Math.max(0, flick.contentHeight - flick.height), flick.contentY + delta))
  }

  function scrollPage(direction) {
    const flick = activeFlickable()
    if (!flick) return
    scrollBy(direction * Math.max(Style.space(120), flick.height * 0.85))
  }

  function scrollToEdge(toBottom) {
    const flick = activeFlickable()
    if (!flick) return
    flick.contentY = toBottom ? Math.max(0, flick.contentHeight - flick.height) : 0
  }

  // Scroll to the active search match (or matched conversation turn) across both prose & code previews.
  function revealMatch() {
    if (app.previewIsCode) {
      codeLinesCol.forceLayout()
      if (activeMatchLine >= 0 && activeMatchLine < codeRepeater.count) {
        const lineItem = codeRepeater.itemAt(activeMatchLine)
        if (lineItem) {
          const targetY = Math.max(0, lineItem.y - codeFlick.height * 0.35)
          codeFlick.contentY = Math.min(Math.max(0, codeFlick.contentHeight - codeFlick.height), targetY)
          return
        }
      }
      codeFlick.contentY = 0
      return
    }
    if (app.previewIsDirList) {
      dirFlick.contentY = 0
      return
    }
    thread.forceLayout()
    const item = messages.itemAt(app.previewMatched)
    let y = 0
    if (item) {
      const text = item.modelData.text || ""
      const offset = activeMatchOffset >= 0 ? activeMatchOffset : Model.matchOffset(text, app.filterText)
      ruler.width = item.body.width
      ruler.text = text.slice(0, offset)
      const depth = item.body.y + ruler.implicitHeight
      y = item.y + (depth > proseFlick.height * 0.65 ? depth - proseFlick.height * 0.35 : 0)
    }
    proseFlick.contentY = 0
    scrollBy(y)
  }

  Connections {
    target: pane.app
    function onPreviewMessagesChanged() { Qt.callLater(pane.revealMatch) }
    function onFilterTextChanged() { Qt.callLater(pane.revealMatch) }
    function onPreviewBodyChanged() { Qt.callLater(pane.revealMatch) }
    function onPreviewMatchIndexChanged() { Qt.callLater(pane.revealMatch) }
  }

  // Clicking inside the preview dismisses open popovers without stealing wheel scrolling.
  MouseArea {
    anchors.fill: parent
    propagateComposedEvents: true
    onPressed: function(mouse) {
      if (pane.app.menu) pane.app.menu = ""
      pane.card.searchInput.forceActiveFocus()
      mouse.accepted = false
    }
  }

  component PreviewArea: Item {
    anchors.fill: parent
    anchors.leftMargin: Style.space(22)
    anchors.rightMargin: Style.space(22)
    anchors.topMargin: previewIdentity.height + Style.space(14)
    anchors.bottomMargin: Style.space(12)
  }

  component Prose: Text {
    width: proseFlick.width
    textFormat: Text.PlainText
    color: pane.card.foreground
    font.family: pane.card.uiFont
    font.pixelSize: Style.font.subtitle
    lineHeight: 1.56
    wrapMode: Text.Wrap
    horizontalAlignment: pane.rtl ? Text.AlignRight : Text.AlignLeft
  }

  component TruncatedNote: Text {
    visible: pane.app.previewTruncated
    textFormat: Text.PlainText
    text: pane.strings.t("preview.truncated").arg(pane.app.fullText ? 64 : 8)
    color: pane.card.foreground
    opacity: pane.card.subtleOpacity
    font.family: pane.card.uiFont
    font.pixelSize: Style.font.caption
  }

  // Vertical pane separator.
  Rectangle {
    anchors.left: parent.left
    width: Style.normalBorderWidth
    height: parent.height
    color: pane.card.hairlineColor
  }

  // ---- Identity header ----------------------------------------------------
  Item {
    id: previewIdentity
    width: parent.width
    height: Math.max(Style.space(68), Style.font.title + Style.font.bodySmall + Style.space(40))

    CornerRectangle {
      id: previewTile
      width: Style.space(36)
      height: Style.space(36)
      radius: Math.min(pane.card.cornerRadius, Style.space(8))
      anchors.left: parent.left
      anchors.leftMargin: Style.space(22)
      anchors.verticalCenter: parent.verticalCenter
      color: pane.card.tileFill

      KindIcon {
        anchors.centerIn: parent
        theme: pane.card
        size: Style.space(20)
        url: pane.app.agentIconUrl(pane.hit?.kind, pane.card.isLight)
        glyph: pane.app.rowGlyph(pane.hit)
        fontSize: Style.font.iconLarge
        color: pane.card.selectedText
        glyphOpacity: 0.90
      }
    }

    Row {
      id: identityTrailing
      anchors.right: parent.right
      anchors.rightMargin: Style.space(22)
      anchors.verticalCenter: parent.verticalCenter
      spacing: Style.space(8)

      // Interactive match stepper when query matches 2+ occurrences in the preview.
      CornerRectangle {
        id: matchChip
        visible: pane.app.previewMatchCount > 1 && !pane.app.currentIsImage && !pane.app.previewNotice
        anchors.verticalCenter: parent.verticalCenter
        width: matchChipRow.implicitWidth + Style.space(12)
        height: Math.max(Style.space(24), Style.font.caption + Style.space(12))
        radius: Math.min(pane.card.cornerRadius, Style.space(6))
        color: matchChipMouse.containsMouse ? pane.card.accent(0.20, 0.18) : pane.card.accent(0.12, 0.11)
        border.width: Style.normalBorderWidth
        border.color: pane.card.accent(0.32, 0.28)

        Row {
          id: matchChipRow
          anchors.centerIn: parent
          spacing: Style.space(5)

          Text {
            anchors.verticalCenter: parent.verticalCenter
            textFormat: Text.PlainText
            text: pane.strings.t("preview.matchProgress")
              .arg(Commons.I18n.formatNumber(pane.app.previewMatchIndex + 1))
              .arg(Commons.I18n.formatNumber(pane.app.previewMatchCount))
            color: pane.card.selectedText
            font.family: pane.card.monoFont
            font.pixelSize: Style.font.caption
            font.weight: Font.DemiBold
          }

          Keycap {
            anchors.verticalCenter: parent.verticalCenter
            theme: pane.card
            label: "⌃G"
            accented: true
            subtle: true
            compact: true
          }
        }

        MouseArea {
          id: matchChipMouse
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onClicked: {
            pane.app.stepPreviewMatch(1)
            pane.card.searchInput.forceActiveFocus()
          }
        }
      }

      LiveBadge {
        id: previewBadge
        anchors.verticalCenter: parent.verticalCenter
        theme: pane.card
        item: pane.hit
      }
    }

    Column {
      anchors.left: previewTile.right
      anchors.leftMargin: Style.space(13)
      anchors.right: identityTrailing.width > 0 ? identityTrailing.left : parent.right
      anchors.rightMargin: identityTrailing.width > 0 ? Style.space(12) : Style.space(22)
      anchors.verticalCenter: parent.verticalCenter
      spacing: Style.space(2)

      Text {
        width: parent.width
        textFormat: Text.PlainText
        text: pane.app.previewTitle(pane.hit)
        color: pane.card.foreground
        font.family: pane.card.uiFont
        font.pixelSize: Style.font.title
        font.weight: Font.DemiBold
        horizontalAlignment: pane.rtl ? Text.AlignRight : Text.AlignLeft
        elide: Text.ElideMiddle
      }

      Text {
        width: parent.width
        textFormat: Text.PlainText
        text: pane.app.previewMeta(pane.hit)
        color: pane.card.foreground
        opacity: pane.card.mutedOpacity
        font.family: pane.card.uiFont
        font.pixelSize: Style.font.bodySmall
        horizontalAlignment: pane.rtl ? Text.AlignRight : Text.AlignLeft
        elide: Text.ElideMiddle
      }
    }

    Rectangle {
      anchors.left: parent.left
      anchors.right: parent.right
      anchors.leftMargin: Style.space(22)
      anchors.rightMargin: Style.space(22)
      anchors.bottom: parent.bottom
      height: Style.normalBorderWidth
      color: pane.card.hairlineColor
    }
  }

  // ---- Conversation & prose preview ---------------------------------------
  PreviewArea {
    visible: !pane.app.currentIsImage && !pane.app.previewNotice && !pane.app.previewIsCode && !pane.app.previewIsDirList
    clip: true

    Flickable {
      id: proseFlick
      anchors.fill: parent
      anchors.rightMargin: Style.space(8)
      boundsBehavior: Flickable.StopAtBounds
      contentHeight: thread.implicitHeight + Style.space(8)
      clip: true
      layer.enabled: proseMask.active
      layer.effect: MultiEffect {
        maskEnabled: true
        maskSource: proseMask
        maskThresholdMin: 0.5
        maskSpreadAtMin: 1.0
      }

      WheelHandler {
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        target: null
        onWheel: function(event) { Util.wheelScroll(proseFlick, event, Style.space(64)) }
      }

      Column {
        id: thread
        width: proseFlick.width
        spacing: Style.space(14)

        Repeater {
          id: messages
          model: pane.app.previewMessages

          CornerRectangle {
            id: turnCard
            required property var modelData
            required property int index
            readonly property bool isMatch: index === pane.app.previewMatched
            readonly property bool multiTurn: pane.app.previewMessages.length > 1
            readonly property bool framed: isMatch && multiTurn
            readonly property alias body: messageText

            width: thread.width
            height: turnCol.implicitHeight + (framed ? Style.space(22) : 0)
            radius: Math.min(pane.card.cornerRadius, Style.space(8))
            color: framed ? pane.card.matchedSurface : "transparent"
            border.width: framed ? Style.normalBorderWidth : 0
            border.color: framed ? pane.card.matchedBorder : "transparent"

            Column {
              id: turnCol
              anchors.left: parent.left
              anchors.right: parent.right
              anchors.top: parent.top
              anchors.leftMargin: turnCard.framed ? Style.space(13) : 0
              anchors.rightMargin: turnCard.framed ? Style.space(13) : 0
              anchors.topMargin: turnCard.framed ? Style.space(11) : 0
              spacing: Style.space(5)

              Item {
                visible: turnCard.modelData.role !== ""
                width: parent.width
                height: roleLabel.implicitHeight

                Text {
                  id: roleLabel
                  anchors.left: parent.left
                  anchors.verticalCenter: parent.verticalCenter
                  textFormat: Text.PlainText
                  text: turnCard.modelData.role === "user"
                    ? pane.strings.t("preview.you")
                    : pane.app.nameOf(pane.hit?.kind ?? "")
                  color: turnCard.isMatch ? pane.card.selectedText : pane.card.foreground
                  opacity: turnCard.isMatch ? 1.0 : pane.card.mutedOpacity
                  font.family: pane.card.uiFont
                  font.pixelSize: Style.font.bodySmall
                  font.weight: Font.DemiBold
                }

                CornerRectangle {
                  visible: turnCard.framed
                  anchors.right: parent.right
                  anchors.verticalCenter: parent.verticalCenter
                  width: matchTag.implicitWidth + Style.space(10)
                  height: matchTag.implicitHeight + Style.space(3)
                  radius: Math.min(pane.card.cornerRadius, Style.space(4))
                  color: pane.card.accent(0.14, 0.14)

                  Text {
                    id: matchTag
                    anchors.centerIn: parent
                    textFormat: Text.PlainText
                    text: pane.strings.t("preview.matchedTurn")
                    color: pane.card.selectedText
                    font.family: pane.card.uiFont
                    font.pixelSize: Style.font.caption
                    font.weight: Font.DemiBold
                  }
                }
              }

              Prose {
                id: messageText
                width: parent.width
                textFormat: turnCard.isMatch && pane.hasQuery ? Text.StyledText : Text.PlainText
                text: turnCard.isMatch && pane.hasQuery
                  ? Model.highlight(turnCard.modelData.text, pane.app.filterText, pane.card.selectedText)
                  : (turnCard.modelData.text ?? "")
                opacity: turnCard.isMatch ? 0.96 : pane.card.mutedOpacity
              }
            }
          }
        }

        TruncatedNote {}
      }

      // Measures text up to the active match to scroll straight to it.
      Prose {
        id: ruler
        visible: false
      }
    }

    ScrollIndicator {
      theme: pane.card
      target: proseFlick
      anchors.top: proseFlick.top
      anchors.bottom: proseFlick.bottom
      anchors.right: parent.right
    }

    Rectangle {
      id: proseMask
      readonly property bool active: (!!Commons.Color.menu.backgroundGradient || !!Border.texture("menu"))
        && proseFlick.contentHeight > proseFlick.height
      readonly property real edge: height > 0 ? proseTopFade.height / height : 0
      anchors.fill: proseFlick
      visible: false
      layer.enabled: active
      gradient: Gradient {
        GradientStop { position: 0; color: Qt.rgba(1, 1, 1, 1 - proseTopFade.opacity) }
        GradientStop { position: proseMask.edge; color: "white" }
        GradientStop { position: 1 - proseMask.edge; color: "white" }
        GradientStop { position: 1; color: Qt.rgba(1, 1, 1, 1 - proseBottomFade.opacity) }
      }
    }

    Rectangle {
      id: proseTopFade
      visible: !proseMask.active
      anchors.left: proseFlick.left
      anchors.right: proseFlick.right
      anchors.top: proseFlick.top
      height: Style.space(22)
      opacity: Math.max(0, Math.min(1, proseFlick.contentY / height))
      gradient: Gradient {
        GradientStop { position: 0; color: pane.surfaceColor }
        GradientStop { position: 1; color: Util.alpha(pane.surfaceColor, 0) }
      }
    }

    Rectangle {
      id: proseBottomFade
      visible: !proseMask.active
      anchors.left: proseFlick.left
      anchors.right: proseFlick.right
      anchors.bottom: proseFlick.bottom
      height: Style.space(24)
      opacity: Math.max(0, Math.min(1, (proseFlick.contentHeight - proseFlick.height - proseFlick.contentY) / height))
      gradient: Gradient {
        GradientStop { position: 0; color: Util.alpha(pane.surfaceColor, 0) }
        GradientStop { position: 1; color: pane.surfaceColor }
      }
    }
  }

  // ---- Code, file, terminal, URL & command preview ------------------------
  PreviewArea {
    visible: !pane.app.currentIsImage && !pane.app.previewNotice && pane.app.previewIsCode

    Column {
      anchors.fill: parent
      spacing: Style.space(6)

      // Outer code frame sits outside the Flickable so scroll fades never smear its borders.
      CornerRectangle {
        id: codeFrame
        width: parent.width
        height: Math.min(
          parent.height - (codeFooter.visible ? codeFooter.implicitHeight + Style.space(6) : 0),
          Math.max(Style.space(44), codeLinesCol.implicitHeight + Style.space(20))
        )
        radius: Math.min(pane.card.cornerRadius, Style.space(7))
        color: pane.card.codeSurface
        border.width: Style.normalBorderWidth
        border.color: pane.card.ink(0.14, 0.10)
        clip: true

        Flickable {
          id: codeFlick
          anchors.fill: parent
          anchors.topMargin: Style.space(10)
          anchors.bottomMargin: Style.space(10)
          anchors.leftMargin: Style.space(10)
          anchors.rightMargin: Style.space(12)
          boundsBehavior: Flickable.StopAtBounds
          contentHeight: codeLinesCol.implicitHeight
          clip: true

          WheelHandler {
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            target: null
            onWheel: function(event) { Util.wheelScroll(codeFlick, event, Style.space(64)) }
          }

          Column {
            id: codeLinesCol
            width: codeFlick.width
            spacing: 0

            Repeater {
              id: codeRepeater
              model: pane.codeLines

              Rectangle {
                id: codeRow
                required property int index
                required property string modelData
                readonly property bool isActiveMatchLine: index === pane.activeMatchLine
                readonly property real gutterWidth: pane.showLineNumbers
                  ? Math.max(Style.space(26), String(pane.codeLines.length).length * Style.space(8) + Style.space(10))
                  : 0

                width: codeLinesCol.width
                height: Math.max(lineText.implicitHeight, Style.font.body * 1.48)
                radius: Math.min(pane.card.cornerRadius, Style.space(3))
                color: isActiveMatchLine ? pane.card.accent(0.14, 0.13) : "transparent"

                Text {
                  visible: pane.showLineNumbers
                  anchors.left: parent.left
                  anchors.top: parent.top
                  width: codeRow.gutterWidth - Style.space(8)
                  textFormat: Text.PlainText
                  text: String(codeRow.index + 1)
                  color: codeRow.isActiveMatchLine ? pane.card.selectedText : pane.card.foreground
                  opacity: codeRow.isActiveMatchLine ? 0.92 : pane.card.subtleOpacity * 0.80
                  horizontalAlignment: Text.AlignRight
                  font.family: pane.card.monoFont
                  font.pixelSize: Style.font.bodySmall
                  lineHeight: 1.48
                }

                Text {
                  id: lineText
                  anchors.left: parent.left
                  anchors.leftMargin: codeRow.gutterWidth
                  anchors.right: parent.right
                  anchors.top: parent.top
                  textFormat: pane.hasQuery ? Text.StyledText : Text.PlainText
                  text: pane.hasQuery
                    ? Model.highlightCode(codeRow.modelData, pane.app.filterText, pane.card.selectedText)
                    : codeRow.modelData
                  color: pane.card.foreground
                  opacity: 0.93
                  font.family: pane.card.monoFont
                  font.pixelSize: Style.font.body
                  lineHeight: 1.48
                  wrapMode: Text.WrapAtWordBoundaryOrAnywhere
                }
              }
            }
          }
        }

        ScrollIndicator {
          theme: pane.card
          target: codeFlick
          anchors.top: codeFlick.top
          anchors.bottom: codeFlick.bottom
          anchors.right: parent.right
          anchors.rightMargin: Style.space(3)
        }

        Rectangle {
          anchors.left: parent.left
          anchors.right: parent.right
          anchors.top: parent.top
          anchors.margins: Style.normalBorderWidth
          height: Style.space(18)
          opacity: Math.max(0, Math.min(1, codeFlick.contentY / height))
          gradient: Gradient {
            GradientStop { position: 0; color: codeFrame.color }
            GradientStop { position: 1; color: Util.alpha(codeFrame.color, 0) }
          }
        }

        Rectangle {
          anchors.left: parent.left
          anchors.right: parent.right
          anchors.bottom: parent.bottom
          anchors.margins: Style.normalBorderWidth
          height: Style.space(22)
          opacity: Math.max(0, Math.min(1, (codeFlick.contentHeight - codeFlick.height - codeFlick.contentY) / height))
          gradient: Gradient {
            GradientStop { position: 0; color: Util.alpha(codeFrame.color, 0) }
            GradientStop { position: 1; color: codeFrame.color }
          }
        }
      }

      Item {
        id: codeFooter
        visible: pane.app.previewTruncated || pane.allCodeLines.length > 1
        width: parent.width
        implicitHeight: codeLinesNote.implicitHeight

        Text {
          id: codeLinesNote
          anchors.left: parent.left
          textFormat: Text.PlainText
          text: pane.strings.tn("preview.lines", pane.allCodeLines.length).arg(Commons.I18n.formatNumber(pane.allCodeLines.length))
          color: pane.card.foreground
          opacity: pane.card.subtleOpacity
          font.family: pane.card.uiFont
          font.pixelSize: Style.font.caption
        }

        TruncatedNote {
          anchors.right: parent.right
        }
      }
    }
  }

  // ---- Live directory contents preview ------------------------------------
  PreviewArea {
    visible: !pane.app.currentIsImage && !pane.app.previewNotice && pane.app.previewIsDirList

    CornerRectangle {
      id: dirFrame
      width: parent.width
      height: Math.min(parent.height, Math.max(Style.space(52), dirCol.implicitHeight + Style.space(16)))
      radius: Math.min(pane.card.cornerRadius, Style.space(7))
      color: pane.card.codeSurface
      border.width: Style.normalBorderWidth
      border.color: pane.card.ink(0.14, 0.10)
      clip: true

      Flickable {
        id: dirFlick
        anchors.fill: parent
        anchors.margins: Style.space(8)
        boundsBehavior: Flickable.StopAtBounds
        contentHeight: dirCol.implicitHeight
        clip: true

        WheelHandler {
          acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
          target: null
          onWheel: function(event) { Util.wheelScroll(dirFlick, event, Style.space(64)) }
        }

        Column {
          id: dirCol
          width: dirFlick.width
          spacing: Style.space(2)

          Repeater {
            model: pane.dirListing.entries

            Item {
              required property var modelData
              width: dirCol.width
              height: Math.max(Style.space(26), Style.font.body + Style.space(10))

              KindIcon {
                id: entryIcon
                anchors.left: parent.left
                anchors.leftMargin: Style.space(6)
                anchors.verticalCenter: parent.verticalCenter
                theme: pane.card
                size: Style.space(14)
                glyph: parent.modelData.isDir ? "󰉋" : "󰈔"
                fontSize: Style.font.iconSmall
                color: parent.modelData.isDir ? pane.card.selectedText : pane.card.foreground
                glyphOpacity: parent.modelData.isDir ? 0.92 : pane.card.mutedOpacity
              }

              Text {
                anchors.left: entryIcon.right
                anchors.leftMargin: Style.space(8)
                anchors.right: parent.right
                anchors.rightMargin: Style.space(6)
                anchors.verticalCenter: parent.verticalCenter
                textFormat: Text.PlainText
                text: parent.modelData.name + (parent.modelData.isDir ? "/" : "")
                color: pane.card.foreground
                opacity: parent.modelData.isDir ? 0.95 : 0.84
                font.family: pane.card.monoFont
                font.pixelSize: Style.font.body
                font.weight: parent.modelData.isDir ? Font.Medium : Font.Normal
                horizontalAlignment: pane.rtl ? Text.AlignRight : Text.AlignLeft
                elide: pane.card.elideEnd
              }
            }
          }

          Text {
            visible: pane.dirListing.entries.length === 0
            width: dirCol.width
            topPadding: Style.space(8)
            bottomPadding: Style.space(8)
            horizontalAlignment: Text.AlignHCenter
            textFormat: Text.PlainText
            text: pane.strings.t("preview.emptyDirectory")
            color: pane.card.foreground
            opacity: pane.card.mutedOpacity
            font.family: pane.card.uiFont
            font.pixelSize: Style.font.body
          }

          Text {
            visible: pane.dirListing.overflow > 0
            leftPadding: Style.space(6)
            topPadding: Style.space(4)
            textFormat: Text.PlainText
            text: pane.strings.t("preview.moreItems").arg(Commons.I18n.formatNumber(pane.dirListing.overflow))
            color: pane.card.foreground
            opacity: pane.card.subtleOpacity
            font.family: pane.card.uiFont
            font.pixelSize: Style.font.caption
          }
        }
      }

      ScrollIndicator {
        theme: pane.card
        target: dirFlick
        anchors.top: dirFlick.top
        anchors.bottom: dirFlick.bottom
        anchors.right: parent.right
        anchors.rightMargin: Style.space(3)
      }

      Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: Style.normalBorderWidth
        height: Style.space(18)
        opacity: Math.max(0, Math.min(1, dirFlick.contentY / height))
        gradient: Gradient {
          GradientStop { position: 0; color: dirFrame.color }
          GradientStop { position: 1; color: Util.alpha(dirFrame.color, 0) }
        }
      }

      Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: Style.normalBorderWidth
        height: Style.space(32)
        opacity: Math.max(0, Math.min(1, (dirFlick.contentHeight - dirFlick.height - dirFlick.contentY) / height))
        gradient: Gradient {
          GradientStop { position: 0; color: Util.alpha(dirFrame.color, 0) }
          GradientStop { position: 1; color: dirFrame.color }
        }
      }
    }
  }

  // ---- Image preview ------------------------------------------------------
  PreviewArea {
    visible: pane.app.currentIsImage

    CornerRectangle {
      anchors.fill: parent
      radius: Math.min(pane.card.cornerRadius, Style.space(7))
      color: pane.card.codeSurface
      border.width: Style.normalBorderWidth
      border.color: pane.card.ink(0.14, 0.10)
      clip: true

      SizedImage {
        anchors.fill: parent
        anchors.margins: Style.space(8)
        url: pane.app.currentIsImage ? Util.fileUrl(pane.hit?.path ?? "") : ""
        verticalAlignment: Image.AlignTop
        asynchronous: true
        smooth: true
      }
    }
  }

  // ---- Centered preview notice (loading / binary / empty / unreadable) ----
  Column {
    readonly property bool isTerminal: pane.app.previewKey !== (pane.hit?.path ?? "")
    visible: pane.app.previewNotice !== ""
    anchors.left: parent.left
    anchors.right: parent.right
    anchors.margins: Style.space(28)
    anchors.verticalCenter: parent.verticalCenter
    anchors.verticalCenterOffset: Style.space(12)
    spacing: Style.space(10)

    KindIcon {
      anchors.horizontalCenter: parent.horizontalCenter
      theme: pane.card
      size: Style.space(34)
      glyph: pane.app.currentIsDir ? "󰉋" : parent.isTerminal ? "󰆍" : "󰈔"
      fontSize: Style.font.displayLarge
      color: pane.card.selectedText
      glyphOpacity: 0.72
    }

    Text {
      visible: pane.app.previewNotice !== "loading"
      width: parent.width
      horizontalAlignment: Text.AlignHCenter
      textFormat: Text.PlainText
      text: pane.app.shortPath(pane.hit?.path ?? "")
      color: pane.card.foreground
      opacity: 0.82
      font.family: pane.card.monoFont
      font.pixelSize: Style.font.body
      elide: Text.ElideMiddle
    }

    Text {
      width: parent.width
      horizontalAlignment: Text.AlignHCenter
      textFormat: Text.PlainText
      text: pane.strings.t("preview." + pane.app.previewNotice)
      color: pane.card.foreground
      opacity: pane.card.mutedOpacity
      font.family: pane.card.uiFont
      font.pixelSize: Style.font.body
    }
  }
}
