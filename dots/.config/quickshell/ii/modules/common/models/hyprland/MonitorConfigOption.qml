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
 * Monitor layout and color settings. Changes are written to ~/.config/hypr/monitors.lua,
 * then Hyprland is reloaded to apply them.
 */
NestableObject {
    id: root

    property var monitors: []
    property var pendingChanges: ({})
    property var saveQueue: []

    readonly property string configuratorScriptPath: Quickshell.shellPath("scripts/hyprland/monitor_configurator.py")
    readonly property string capsScriptPath: Quickshell.shellPath("scripts/hyprland/monitor_caps.py")
    readonly property string monitorsLuaPath: FileUtils.trimFileProtocol(`${Directories.config}/hypr/monitors.lua`)

    Component.onCompleted: fetchProc.running = true

    Connections {
        target: Hyprland
        function onRawEvent(event) {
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
        id: saveTimer
        interval: 800
        onTriggered: root.save()
    }

    function updateMonitor(index: int, changes: var) {
        const next = root.monitors.slice()
        next[index] = Object.assign({}, next[index], changes)
        root.monitors = next

        const pending = Object.assign({}, root.pendingChanges)
        pending[index] = Object.assign({}, pending[index] ?? {}, changes)
        root.pendingChanges = pending
    }

    // Debounced: every save reloads Hyprland
    function update(index: int, changes: var) {
        root.updateMonitor(index, changes)
        saveTimer.restart()
    }

    // Positions from the layout canvas, one entry per monitor
    function commitPositions(positions: var) {
        for (let i = 0; i < positions.length; i++) {
            const m = root.monitors[i]
            if (m.x !== positions[i].x || m.y !== positions[i].y)
                root.updateMonitor(i, { x: positions[i].x, y: positions[i].y })
        }
        saveTimer.stop()
        root.save()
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
            return
        }
        saveProc.command = root.saveQueue[0]
        root.saveQueue = root.saveQueue.slice(1)
        saveProc.running = true
    }

    function logicalWidth(m: var): real {
        return (m.transform === 1 || m.transform === 3) ? m.height : m.width
    }

    function logicalHeight(m: var): real {
        return (m.transform === 1 || m.transform === 3) ? m.width : m.height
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

    Process {
        id: saveProc
        onExited: root.runQueue()
    }

    Process {
        id: reloadProc
        command: ["hyprctl", "reload"]
    }
}
