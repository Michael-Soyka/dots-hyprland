import QtQuick
import QtQuick.Layouts
import qs.services

/**
 * Text field for a string Hyprland option. Applied on Enter or focus loss; empty resets it.
 */
MaterialTextField {
    id: root

    required property string optionKey
    readonly property string current: String(HyprlandOptions.get(root.optionKey, ""))

    Layout.fillWidth: true
    wrapMode: TextInput.NoWrap

    Component.onCompleted: text = current
    onCurrentChanged: {
        if (!activeFocus) text = current;
    }
    onEditingFinished: {
        if (text !== current) HyprlandOptions.apply(root.optionKey, text.trim());
    }
}
