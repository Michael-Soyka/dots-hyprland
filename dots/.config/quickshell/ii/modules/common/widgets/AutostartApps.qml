import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions

/**
 * Editor for Config.options.hyprland.autostartApps.
 * Apps are launched by scripts/hyprland/autostart.py once per session.
 */
ColumnLayout {
    id: root
    Layout.fillWidth: true
    spacing: 4

    readonly property var autostart: Config.options.hyprland.autostartApps
    property bool writing: false

    ListModel {
        id: entries
    }

    function snapshot() {
        const list = []
        for (let i = 0; i < entries.count; i++) {
            const entry = entries.get(i)
            list.push({ cmd: entry.cmd, workspace: entry.workspace, delay: entry.delay })
        }
        return list
    }

    function configSnapshot() {
        const list = (root.autostart.apps ?? []).map(app => ({ cmd: app.cmd ?? "", workspace: app.workspace ?? 1, delay: app.delay ?? 0 }))
        return list
    }

    function loadFromConfig() {
        entries.clear()
        for (const app of root.configSnapshot()) entries.append(app)
    }

    function commit() {
        root.writing = true
        root.autostart.apps = root.snapshot()
        root.writing = false
    }

    function setField(index, key, value) {
        if (index < 0 || index >= entries.count || entries.get(index)[key] === value) return
        entries.setProperty(index, key, value)
        root.commit()
    }

    function addEntry() {
        entries.append({ cmd: "", workspace: 1, delay: 0 })
        root.commit()
    }

    function removeEntry(index) {
        entries.remove(index)
        root.commit()
    }

    Component.onCompleted: root.loadFromConfig()

    Connections {
        target: root.autostart
        function onAppsChanged() {
            if (root.writing) return
            if (JSON.stringify(root.snapshot()) !== JSON.stringify(root.configSnapshot())) root.loadFromConfig()
        }
    }

    ConfigRow {
        ConfigSwitch {
            buttonIcon: "check"
            text: Translation.tr("Enable")
            checked: root.autostart.enable
            onCheckedChanged: root.autostart.enable = checked
        }
        RippleButtonWithIcon {
            visible: root.autostart.enable
            materialIcon: "play_arrow"
            mainText: Translation.tr("Run all now")
            onClicked: Quickshell.execDetached([`${Directories.scriptPath}/hyprland/autostart.py`, "--force"])
        }
    }

    StyledText {
        Layout.fillWidth: true
        Layout.leftMargin: 8
        visible: root.autostart.enable && entries.count === 0
        wrapMode: Text.Wrap
        color: Appearance.colors.colSubtext
        font.pixelSize: Appearance.font.pixelSize.small
        text: Translation.tr("No apps yet. Each app opens on its workspace when the shell starts.")
    }

    Repeater {
        model: entries

        delegate: ColumnLayout {
            id: entryItem
            required property int index
            required property var model
            Layout.fillWidth: true
            Layout.topMargin: 6
            spacing: 4
            visible: root.autostart.enable

            RowLayout {
                Layout.fillWidth: true
                Layout.leftMargin: 8
                Layout.rightMargin: 8

                MaterialTextField {
                    id: commandField
                    Layout.fillWidth: true
                    wrapMode: TextInput.NoWrap
                    placeholderText: Translation.tr("App %1 command, e.g. firefox").arg(entryItem.index + 1)
                    text: entryItem.model.cmd
                    onEditingFinished: root.setField(entryItem.index, "cmd", text.trim())
                }

                RippleButton {
                    implicitWidth: 36
                    implicitHeight: 36
                    buttonRadius: width / 2
                    colBackground: ColorUtils.transparentize(Appearance.colors.colError, 0.85)
                    colBackgroundHover: ColorUtils.transparentize(Appearance.colors.colError, 0.6)
                    colRipple: ColorUtils.transparentize(Appearance.colors.colError, 0.5)
                    onClicked: root.removeEntry(entryItem.index)
                    contentItem: MaterialSymbol {
                        anchors.centerIn: parent
                        horizontalAlignment: Text.AlignHCenter
                        text: "delete"
                        iconSize: Appearance.font.pixelSize.normal
                        color: Appearance.colors.colError
                    }
                    StyledToolTip {
                        text: Translation.tr("Remove")
                    }
                }
            }

            ConfigRow {
                uniform: true
                ConfigSpinBox {
                    icon: "workspaces"
                    text: Translation.tr("Workspace")
                    value: entryItem.model.workspace
                    from: 1
                    to: 20
                    onValueModified: root.setField(entryItem.index, "workspace", value)
                }
                ConfigSpinBox {
                    icon: "timer"
                    text: Translation.tr("Delay after launch (s)")
                    value: entryItem.model.delay
                    from: 0
                    to: 60
                    onValueModified: root.setField(entryItem.index, "delay", value)
                }
            }
        }
    }

    RippleButtonWithIcon {
        Layout.alignment: Qt.AlignLeft
        Layout.leftMargin: 8
        visible: root.autostart.enable
        materialIcon: "add"
        mainText: Translation.tr("Add app")
        onClicked: root.addEntry()
    }
}
