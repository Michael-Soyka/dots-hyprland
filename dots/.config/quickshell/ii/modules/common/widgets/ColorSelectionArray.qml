import QtQuick
import QtQuick.Layouts
import qs.modules.common
import qs.modules.common.widgets

/**
 * Row of palette swatches. Options are Appearance.colors roles without the "col" prefix.
 */
RowLayout {
    id: root
    Layout.fillWidth: true
    Layout.leftMargin: 8
    Layout.rightMargin: 8
    spacing: 10

    property string icon: "palette"
    property string text: ""
    property string currentValue: ""
    property list<string> options: ["primary", "secondary", "tertiary", "primaryContainer", "secondaryContainer", "tertiaryContainer"]
    signal selected(string newValue)

    OptionalMaterialSymbol {
        icon: root.icon
        iconSize: Appearance.font.pixelSize.larger
        opacity: root.enabled ? 1 : 0.4
    }

    StyledText {
        Layout.fillWidth: true
        text: root.text
        color: Appearance.colors.colOnSecondaryContainer
        opacity: root.enabled ? 1 : 0.4
    }

    Flow {
        Layout.preferredWidth: implicitWidth
        spacing: 6

        Repeater {
            model: root.options
            delegate: Item {
                id: slot
                required property string modelData
                readonly property bool isSelected: root.currentValue === modelData

                implicitWidth: 36
                implicitHeight: 36

                Rectangle {
                    anchors.centerIn: parent
                    width: slot.isSelected ? parent.width : parent.width - 8
                    height: width
                    radius: slot.isSelected ? Appearance.rounding.small : width / 2
                    color: "transparent"
                    border.width: slot.isSelected ? 2 : 0
                    border.color: Appearance.colors.colOnLayer1

                    Behavior on radius {
                        animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
                    }
                    Behavior on width {
                        animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
                    }
                }

                Rectangle {
                    anchors.centerIn: parent
                    width: parent.width - 8
                    height: width
                    radius: slot.isSelected ? Appearance.rounding.small - 4 : width / 2
                    color: Appearance.colors[`col${slot.modelData.charAt(0).toUpperCase()}${slot.modelData.slice(1)}`]
                    border.width: 1
                    border.color: Appearance.colors.colOutlineVariant

                    Behavior on radius {
                        animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
                    }
                }

                MouseArea {
                    id: swatchMouseArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.selected(slot.modelData)

                    StyledToolTip {
                        extraVisibleCondition: false
                        alternativeVisibleCondition: swatchMouseArea.containsMouse
                        text: slot.modelData
                    }
                }
            }
        }
    }
}
