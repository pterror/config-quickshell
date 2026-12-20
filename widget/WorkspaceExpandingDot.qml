import QtQuick
import qs
import qs.component

Rectangle {
  property int size: 12
  property int focusedWidth: size * 2 + 8
  property real animationVelocity: -1
  property int animationDuration: 150
  property color focusedColor: Config._.style.accentFg
  property color visibleColor: Qt.rgba(focusedColor.r, focusedColor.g, focusedColor.b, focusedColor.a * 0.9)
  property color activeColor: Config._.style.primaryFg
  property color emptyColor: Config._.style.secondaryFg
  property real expansionScale: 1
  readonly property real expandedWidthDelta: focusedWidth - size
  property real animatedExpansion: modelData?.focused ? expandedWidthDelta : 0
  implicitWidth: size + animatedExpansion * expansionScale
  implicitHeight: size
  radius: size / 2
	Behavior on animatedExpansion {
    SmoothedAnimation {
      velocity: animationVelocity
      duration: animationDuration
    }
  }
	Behavior on color { PropertyAnimation { duration: animationDuration } }

  visible: !Config.isSpecialWorkspace(modelData?.name)
  color: {
    if (modelData?.focused)
      return focusedColor
    if (modelData?.visible)
      return visibleColor
    if (modelData?.occupied)
      return Qt.rgba(activeColor.r, activeColor.g, activeColor.b, activeColor.a * 0.7)
    return emptyColor
  }
}
