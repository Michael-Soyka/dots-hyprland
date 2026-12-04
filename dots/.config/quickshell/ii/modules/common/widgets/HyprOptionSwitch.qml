import QtQuick
import qs.services

ConfigSwitch {
    id: root

    required property string optionKey
    property bool fallback: false

    function source(): bool {
        return Boolean(HyprlandOptions.get(root.optionKey, root.fallback));
    }

    checked: root.source()
    onCheckedChanged: {
        if (checked === root.source()) return;
        HyprlandOptions.apply(root.optionKey, checked);
        // Clicking assigns `checked`, which drops the binding
        checked = Qt.binding(root.source);
    }
}
