pragma ComponentBehavior: Bound
import QtQml
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import qs.modules.common
import qs.modules.common.functions
import "../"

/**
 * Monitor layout and color settings.
 * Edits stay in a draft until apply(): it writes ~/.config/hypr/monitors.lua, reloads Hyprland
 * and waits for keep(); without it the previous file is restored after `confirmTimeout` seconds.
 */
NestableObject {
    id: root

    property var monitors: []
    property var pendingChanges: ({})
    property var saveQueue: []
    readonly property bool dirty: Object.keys(root.pendingChanges).length > 0

    readonly property int confirmTimeout: 15
    property bool confirming: false
    property int secondsLeft: 0
    property bool backupExists: false
    property string backupText: ""

    readonly property string configuratorScriptPath: Quickshell.shellPath("scripts/hyprland/monitor_configurator.py")
    readonly property string capsScriptPath: Quickshell.shellPath("scripts/hyprland/monitor_caps.py")
    readonly property string monitorsLuaPath: FileUtils.trimFileProtocol(`${Directories.config}/hypr/monitors.lua`)

    Component.onCompleted: fetchProc.running = true

    Connections {
        target: Hyprland
        function onRawEvent(event) {
            // Keep the draft until it's applied or discarded
            if (root.dirty) return
            if (["monitoradded", "monitoraddedv2", "monitorremoved", "monitorlayout", "configreloaded"].includes(event.name))
                refreshTimer.restart()
        }
    }

    Timer {
        id: refreshTimer
        interval: 300
        onTriggered: fetchProc.running = true
    }

    Timer {
        id: countdownTimer
        interval: 1000
        repeat: true
        running: root.confirming
        onTriggered: {
            root.secondsLeft -= 1
            if (root.secondsLeft <= 0) root.revert()
        }
    }

    // Draft edit; nothing is written until apply()
    function update(index: int, changes: var) {
        const next = root.monitors.slice()
        next[index] = Object.assign({}, next[index], changes)
        root.monitors = next

        const pending = Object.assign({}, root.pendingChanges)
        pending[index] = Object.assign({}, pending[index] ?? {}, changes)
        root.pendingChanges = pending
    }

    function discard() {
        root.pendingChanges = {}
        fetchProc.running = true
    }

    function apply() {
        if (!root.dirty || root.confirming || backupProc.running || saveProc.running) return
        backupProc.running = true
    }

    function keep() {
        root.confirming = false
    }

    function revert() {
        root.confirming = false
        restoreProc.command = root.backupExists
            ? ["bash", "-c", 'printf "%s" "$1" > "$0"', root.monitorsLuaPath, root.backupText]
            : ["rm", "-f", root.monitorsLuaPath]
        restoreProc.running = true
    }

    function mergeByName(patchByName: var) {
        root.monitors = root.monitors.map(mon => {
            const patch = patchByName[mon.name]
            return patch ? Object.assign({}, mon, patch) : mon
        })
    }

    function modeToLua(m: var): string {
        const parts = m.currentMode.match(/(\d+)x(\d+)@([\d.]+)Hz/)
        return parts ? `${parts[1]}x${parts[2]}@${parseFloat(parts[3])}` : m.currentMode
    }

    function fieldsToWrite(m: var, changed: var): var {
        const setPairs = {}
        const resetKeys = []
        const has = key => changed[key] !== undefined

        if (has("disabled")) {
            if (m.disabled) setPairs["disabled"] = "1"
            else resetKeys.push("disabled")
        }
        if (has("x") || has("y")) setPairs["position"] = `${m.x}x${m.y}`
        if (has("currentMode")) setPairs["mode"] = root.modeToLua(m)
        if (has("scale")) setPairs["scale"] = m.scale
        if (has("transform")) {
            if (m.transform) setPairs["transform"] = m.transform
            else resetKeys.push("transform")
        }
        if (has("bitdepth")) {
            if (m.bitdepth) setPairs["bitdepth"] = m.bitdepth
            else resetKeys.push("bitdepth")
        }
        if (has("cm")) {
            if (m.cm && m.cm !== "auto") setPairs["cm"] = m.cm
            else resetKeys.push("cm")
        }
        if (has("sdrBrightness")) setPairs["sdrbrightness"] = m.sdrBrightness
        if (has("sdrSaturation")) setPairs["sdrsaturation"] = m.sdrSaturation
        if (has("minLuminance")) setPairs["min_luminance"] = m.minLuminance
        if (has("maxLuminance")) setPairs["max_luminance"] = m.maxLuminance
        if (has("maxAvgLuminance")) setPairs["max_avg_luminance"] = m.maxAvgLuminance
        if (has("sdrMinLuminance")) setPairs["sdr_min_luminance"] = m.sdrMinLuminance
        if (has("sdrMaxLuminance")) setPairs["sdr_max_luminance"] = m.sdrMaxLuminance

        const result = { setPairs, resetKeys }
        return result
    }

    function save() {
        const queue = root.saveQueue.slice()
        for (const index in root.pendingChanges) {
            const m = root.monitors[index]
            if (!m?.name) continue
            const { setPairs, resetKeys } = root.fieldsToWrite(m, root.pendingChanges[index])
            if (Object.keys(setPairs).length === 0 && resetKeys.length === 0) continue

            const args = [root.configuratorScriptPath, "--file", root.monitorsLuaPath, "--output", m.name]
            for (const key in setPairs) args.push("--set", key, String(setPairs[key]))
            for (const key of resetKeys) args.push("--reset", key)
            queue.push(args)
        }
        root.pendingChanges = {}
        if (queue.length === 0) return
        root.saveQueue = queue
        root.runQueue()
    }

    // One writer at a time: every run rewrites the same file
    function runQueue() {
        if (saveProc.running) return
        if (root.saveQueue.length === 0) {
            reloadProc.running = true
            root.secondsLeft = root.confirmTimeout
            root.confirming = true
            return
        }
        saveProc.command = root.saveQueue[0]
        root.saveQueue = root.saveQueue.slice(1)
        saveProc.running = true
    }

    // Size in layout coordinates: rotated and divided by scale
    function logicalWidth(m: var): int {
        return Math.round(((m.transform % 2 === 1) ? m.height : m.width) / (m.scale || 1))
    }

    function logicalHeight(m: var): int {
        return Math.round(((m.transform % 2 === 1) ? m.width : m.height) / (m.scale || 1))
    }

    Process {
        id: fetchProc
        command: ["hyprctl", "monitors", "all", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.monitors = JSON.parse(text).map(m => ({
                        name: m.name,
                        description: m.description,
                        width: m.width,
                        height: m.height,
                        refreshRate: m.refreshRate,
                        x: m.x,
                        y: m.y,
                        scale: m.scale,
                        transform: m.transform ?? 0,
                        disabled: m.disabled,
                        availableModes: m.availableModes,
                        currentMode: `${m.width}x${m.height}@${m.refreshRate.toFixed(2)}Hz`,
                        cm: m.colorManagementPreset ?? "auto",
                        sdrBrightness: m.sdrBrightness ?? 1.0,
                        sdrSaturation: m.sdrSaturation ?? 1.0,
                        sdrMinLuminance: m.sdrMinLuminance ?? 0,
                        sdrMaxLuminance: m.sdrMaxLuminance ?? 0,
                        // Only known from monitors.lua
                        bitdepth: null,
                        minLuminance: null,
                        maxLuminance: null,
                        maxAvgLuminance: null,
                        // From EDID; null = unknown
                        hdrSupported: null,
                        maxBpc: null
                    }))
                    if (root.monitors.length > 0) {
                        capsProc.command = [root.capsScriptPath, ...root.monitors.map(mon => mon.name)]
                        capsProc.running = true
                        dumpProc.command = [root.configuratorScriptPath, "--file", root.monitorsLuaPath, "--dump-all"]
                        dumpProc.running = true
                    }
                } catch (e) {
                    console.log("[MonitorConfigOption] Failed to parse monitors:", e)
                }
            }
        }
    }

    Process {
        id: capsProc
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const caps = JSON.parse(text)
                    const patch = {}
                    for (const name in caps)
                        patch[name] = { hdrSupported: caps[name].hdr, maxBpc: caps[name].maxBpc }
                    root.mergeByName(patch)
                } catch (e) {
                    console.log("[MonitorConfigOption] Failed to parse EDID caps:", e)
                }
            }
        }
    }

    Process {
        id: dumpProc
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const dump = JSON.parse(text)
                    const patch = {}
                    for (const name in dump) {
                        const d = dump[name]
                        patch[name] = {
                            bitdepth: d.bitdepth ?? null,
                            minLuminance: d.min_luminance ?? null,
                            maxLuminance: d.max_luminance ?? null,
                            maxAvgLuminance: d.max_avg_luminance ?? null
                        }
                    }
                    root.mergeByName(patch)
                } catch (e) {
                    console.log("[MonitorConfigOption] Failed to parse monitors.lua:", e)
                }
            }
        }
    }

    // First char tells whether monitors.lua existed, the rest is its content
    Process {
        id: backupProc
        command: ["bash", "-c", 'if [ -f "$0" ]; then printf 1; cat "$0"; else printf 0; fi', root.monitorsLuaPath]
        stdout: StdioCollector {
            onStreamFinished: {
                root.backupExists = text.startsWith("1")
                root.backupText = text.slice(1)
                root.save()
            }
        }
    }

    Process {
        id: saveProc
        onExited: root.runQueue()
    }

    Process {
        id: reloadProc
        command: ["hyprctl", "reload"]
    }

    Process {
        id: restoreProc
        onExited: reloadProc.running = true
    }
}
