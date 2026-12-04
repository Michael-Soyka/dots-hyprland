pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Hyprland

import qs.modules.common
import qs.modules.common.functions

/**
 * Configs Hyprland
 */
Singleton {
    id: root
    
    signal reloaded()

    readonly property string configuratorScriptPath: Quickshell.shellPath("scripts/hyprland/hyprconfigurator.py")
    readonly property string idleConfiguratorScriptPath: Quickshell.shellPath("scripts/hyprland/hypridleconfigurator.py")
    readonly property string shellOverridesPath: FileUtils.trimFileProtocol(`${Directories.config}/hypr/hyprland/shellOverrides/main.lua`)
    readonly property string animOverridesPath: FileUtils.trimFileProtocol(`${Directories.config}/hypr/hyprland/shellOverrides/animations.lua`)
    readonly property string hypridlePath: FileUtils.trimFileProtocol(`${Directories.config}/hypr/hypridle.conf`)

    readonly property string borderActiveKey: "general:col:active_border"
    readonly property string borderInactiveKey: "general:col:inactive_border"

    function set(key: string, value: var) {
        root.setMany({ [key]: value })
    }
    
    function setMany(entries: var) {
        let args = [root.configuratorScriptPath, "--file", root.shellOverridesPath]
        for (let key in entries) {
            args.push("--set", key, String(entries[key]))
        }
        Quickshell.execDetached(args)
    }
    
    function reset(key: string) {
        root.resetMany([key])
    }
    
    function resetMany(keys: list<string>) {
        let args = [root.configuratorScriptPath, "--file", root.shellOverridesPath]
        for (let i = 0; i < keys.length; i++) {
            args.push("--reset", keys[i])
        }
        Quickshell.execDetached(args)
    }

    function setAnimPreset(preset: string) {
        Quickshell.execDetached(["bash", "-c", '"$0" --anim-preset "$1" --anim-file "$2" && hyprctl reload', //
            root.configuratorScriptPath, preset, root.animOverridesPath])
    }

    // Timeouts in seconds, 0 removes the listener
    function setIdle(lock: int, screenOff: int, suspend: int) {
        Quickshell.execDetached(["bash", "-c", //
            '"$0" --file "$1" --lock "$2" --screen-off "$3" --suspend "$4" && { pkill -x hypridle; setsid -f hypridle >/dev/null 2>&1; }', //
            root.idleConfiguratorScriptPath, root.hypridlePath, String(lock), String(screenOff), String(suspend)])
    }

    // Hyprland wants rgba(RRGGBBAA); only RGB of the palette color is used
    function toHyprColor(color: color, opacity: real): string {
        const hex = v => Math.round(Math.max(0, Math.min(1, v)) * 255).toString(16).padStart(2, "0")
        return `rgba(${hex(color.r)}${hex(color.g)}${hex(color.b)}${hex(opacity)})`
    }

    function roleColor(role: string): color {
        return Appearance.colors[`col${role.charAt(0).toUpperCase()}${role.slice(1)}`]
    }

    function applyBorderColors() {
        const opts = Config.options.hyprland.borderColor
        if (!opts.enable) return
        root.setMany({
            [root.borderActiveKey]: root.toHyprColor(root.roleColor(opts.activeRole), opts.activeOpacity),
            [root.borderInactiveKey]: root.toHyprColor(root.roleColor(opts.inactiveRole), opts.inactiveOpacity)
        })
    }

    function resetBorderColors() {
        root.resetMany([root.borderActiveKey, root.borderInactiveKey])
    }

    Connections {
        target: Hyprland

        function onRawEvent(event) {
            if (event.name == "configreloaded") {
                root.reloaded()
            }
        }
    }
}
