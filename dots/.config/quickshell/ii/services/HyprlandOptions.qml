pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io

/**
 * Live values of Hyprland options shown in settings.
 * Reads them with `hyprctl getoption`, writes through HyprlandConfig overrides.
 */
Singleton {
    id: root

    readonly property list<string> keys: [
        "general:layout", "general:gaps_in", "general:gaps_out", "general:border_size",
        "general:resize_on_border", "general:extend_border_grab_area", "general:allow_tearing",
        "decoration:rounding", "decoration:active_opacity", "decoration:inactive_opacity",
        "decoration:blur:enabled", "decoration:blur:size", "decoration:blur:passes",
        "decoration:blur:noise", "decoration:blur:vibrancy",
        "decoration:shadow:enabled", "decoration:shadow:range", "decoration:dim_inactive", "decoration:dim_strength",
        "animations:enabled",
        "input:kb_layout", "input:kb_variant", "input:kb_options", "input:numlock_by_default",
        "input:repeat_delay", "input:repeat_rate", "input:follow_mouse",
        "input:sensitivity", "input:accel_profile", "input:force_no_accel", "input:left_handed",
        "input:touchpad:natural_scroll", "input:touchpad:disable_while_typing", "input:touchpad:clickfinger_behavior",
        "input:touchpad:scroll_factor", "input:touchpad:tap-to-click", "input:touchpad:tap-and-drag",
        "input:touchpad:middle_button_emulation",
        "misc:focus_on_activate", "misc:vrr", "misc:disable_hyprland_logo", "misc:disable_splash_rendering",
        "misc:mouse_move_enables_dpms", "misc:key_press_enables_dpms", "misc:animate_manual_resizes",
        "misc:enable_swallow", "misc:middle_click_paste", "misc:close_special_on_empty",
        "cursor:no_hardware_cursors", "cursor:inactive_timeout", "cursor:hide_on_key_press", "cursor:warp_on_change_workspace",
        "dwindle:preserve_split", "dwindle:smart_split", "dwindle:force_split", "dwindle:default_split_ratio",
        "master:new_status", "master:mfact", "master:orientation",
        "xwayland:force_zero_scaling", "render:direct_scanout",
        "binds:workspace_back_and_forth", "binds:allow_workspace_cycles", "group:auto_group"
    ]

    property var values: ({})

    function get(key: string, fallback: var): var {
        const value = root.values[key]
        return value === undefined ? fallback : value
    }

    function apply(key: string, value: var) {
        root.values = Object.assign({}, root.values, { [key]: value })
        // 0/1 works for both bool and int-typed switches
        let sent = value
        if (typeof value === "boolean") sent = value ? 1 : 0
        else if (value === "") sent = "[[EMPTY]]"
        HyprlandConfig.set(key, sent)
    }

    function refresh() {
        readProc.running = false
        readProc.running = true
    }

    Connections {
        target: HyprlandConfig
        function onReloaded() {
            root.refresh()
        }
    }

    Process {
        id: readProc
        // "css" holds gaps as "top right bottom left"; only uniform gaps are edited here
        command: ["bash", "-c", `for key in "$@"; do hyprctl getoption "$key" -j; done | jq -c '
            if has("bool") then {key: .option, value: .bool}
            elif has("int") then {key: .option, value: .int}
            elif has("float") then {key: .option, value: .float}
            elif has("str") then {key: .option, value: (if .str == "[[EMPTY]]" then "" else .str end)}
            elif has("css") then {key: .option, value: (.css | split(" ")[0] | tonumber)}
            else empty end'`, "bash", ...root.keys]
        stdout: StdioCollector {
            onStreamFinished: {
                const next = {}
                for (const line of text.split("\n")) {
                    if (line.trim().length === 0) continue
                    try {
                        const entry = JSON.parse(line)
                        next[entry.key] = entry.value
                    } catch (e) {
                        console.log("[HyprlandOptions] Failed to parse option:", line)
                    }
                }
                root.values = next
            }
        }
    }
}
