pragma ComponentBehavior: Bound
import QtQuick
import qs.modules.common
import qs.modules.common.widgets

/**
 * Monitor layout editor. A dragged monitor follows the cursor; its outline shows where it
 * lands: always against an edge of another monitor, never overlapping, aligned to edges and
 * centers when close. Positions go to the draft of `monitorConfig`.
 */
Item {
    id: root

    required property var monitorConfig
    property int selectedIndex: 0
    property real padding: 24
    property real snapDistance: 16 // Canvas pixels

    property int draggingIndex: -1
    property point dragPos: Qt.point(0, 0) // Layout coordinates, follows the cursor
    property point snapPos: Qt.point(0, 0) // Where the dragged monitor lands

    // Frozen while dragging so the view doesn't rescale under the cursor
    property var frozenView: null
    readonly property var view: root.frozenView ?? root.computeView(-1)

    implicitHeight: 240

    function lw(m: var): int {
        return root.monitorConfig.logicalWidth(m);
    }

    function lh(m: var): int {
        return root.monitorConfig.logicalHeight(m);
    }

    // With `dragIndex`, fits the other monitors plus room for the dragged one on every side
    function computeView(dragIndex: int): var {
        const mons = root.monitorConfig.monitors;
        let minX = Infinity, minY = Infinity, maxX = -Infinity, maxY = -Infinity;
        mons.forEach((m, i) => {
            if (m.disabled || i === dragIndex) return;
            minX = Math.min(minX, m.x);
            minY = Math.min(minY, m.y);
            maxX = Math.max(maxX, m.x + root.lw(m));
            maxY = Math.max(maxY, m.y + root.lh(m));
        });
        if (minX === Infinity) {
            minX = 0;
            minY = 0;
            maxX = 1920;
            maxY = 1080;
        }
        if (dragIndex >= 0) {
            const dragged = mons[dragIndex];
            minX -= root.lw(dragged);
            maxX += root.lw(dragged);
            minY -= root.lh(dragged);
            maxY += root.lh(dragged);
        }
        const boundsW = maxX - minX;
        const boundsH = maxY - minY;
        const scale = Math.min((root.width - (root.padding * 2)) / boundsW, (root.height - (root.padding * 2)) / boundsH);
        const result = {
            scale: scale,
            offsetX: ((root.width - (boundsW * scale)) / 2) - (minX * scale),
            offsetY: ((root.height - (boundsH * scale)) / 2) - (minY * scale)
        };
        return result;
    }

    function overlaps(ax: real, ay: real, aw: real, ah: real, bx: real, by: real, bw: real, bh: real): bool {
        return ax < bx + bw && ax + aw > bx && ay < by + bh && ay + ah > by;
    }

    // Closest spot to (rx, ry) touching another monitor's edge without overlapping any
    function snap(index: int, rx: real, ry: real): point {
        const mons = root.monitorConfig.monitors;
        const me = mons[index];
        const w = root.lw(me);
        const h = root.lh(me);
        const others = mons.filter((m, i) => i !== index && !m.disabled);
        if (others.length === 0) {
            const origin = Qt.point(0, 0);
            return origin;
        }

        const threshold = root.snapDistance / root.view.scale;
        const clamp = (v, lo, hi) => Math.max(lo, Math.min(hi, v));
        const align = (v, targets) => {
            let best = v;
            let bestDistance = threshold;
            for (const t of targets) {
                const d = Math.abs(v - t);
                if (d < bestDistance) {
                    bestDistance = d;
                    best = t;
                }
            }
            return best;
        };

        const candidates = [];
        for (const o of others) {
            const ow = root.lw(o);
            const oh = root.lh(o);
            // Require some shared edge so the cursor can cross between them
            const minShared = Math.round(Math.min(h, oh) / 10);
            const cy = align(clamp(ry, o.y - h + minShared, o.y + oh - minShared), [o.y, o.y + oh - h, o.y + ((oh - h) / 2)]);
            candidates.push(Qt.point(o.x + ow, cy), Qt.point(o.x - w, cy));
            const minSharedX = Math.round(Math.min(w, ow) / 10);
            const cx = align(clamp(rx, o.x - w + minSharedX, o.x + ow - minSharedX), [o.x, o.x + ow - w, o.x + ((ow - w) / 2)]);
            candidates.push(Qt.point(cx, o.y + oh), Qt.point(cx, o.y - h));
        }

        let best = Qt.point(me.x, me.y);
        let bestDistance = Infinity;
        for (const c of candidates) {
            const x = Math.round(c.x);
            const y = Math.round(c.y);
            if (others.some(o => root.overlaps(x, y, w, h, o.x, o.y, root.lw(o), root.lh(o)))) continue;
            const d = Math.hypot(x - rx, y - ry);
            if (d < bestDistance) {
                bestDistance = d;
                best = Qt.point(x, y);
            }
        }
        return best;
    }

    function beginDrag(index: int) {
        root.frozenView = root.computeView(index);
        const m = root.monitorConfig.monitors[index];
        root.dragPos = Qt.point(m.x, m.y);
        root.snapPos = Qt.point(m.x, m.y);
        root.draggingIndex = index;
    }

    function cancelDrag() {
        root.draggingIndex = -1;
        root.frozenView = null;
    }

    // Writes the snapped position, then shifts the layout so it starts at 0,0
    function endDrag() {
        const index = root.draggingIndex;
        const target = root.snapPos;
        root.draggingIndex = -1;
        root.frozenView = null;

        const mons = root.monitorConfig.monitors;
        const positions = mons.map((m, i) => i === index ? { x: target.x, y: target.y } : { x: m.x, y: m.y });
        let minX = Infinity, minY = Infinity;
        mons.forEach((m, i) => {
            if (m.disabled) return;
            minX = Math.min(minX, positions[i].x);
            minY = Math.min(minY, positions[i].y);
        });
        mons.forEach((m, i) => {
            if (m.disabled) return;
            const x = positions[i].x - minX;
            const y = positions[i].y - minY;
            if (x !== m.x || y !== m.y) root.monitorConfig.update(i, { x: x, y: y });
        });
    }

    Rectangle {
        anchors.fill: parent
        radius: Appearance.rounding.normal
        color: Appearance.colors.colLayer1
        border.width: 1
        border.color: Appearance.colors.colLayer0Border
        clip: true

        // Landing spot of the dragged monitor
        Rectangle {
            visible: root.draggingIndex >= 0
            z: 50
            x: root.view.offsetX + (root.snapPos.x * root.view.scale)
            y: root.view.offsetY + (root.snapPos.y * root.view.scale)
            width: root.draggingIndex >= 0 ? root.lw(root.monitorConfig.monitors[root.draggingIndex]) * root.view.scale : 0
            height: root.draggingIndex >= 0 ? root.lh(root.monitorConfig.monitors[root.draggingIndex]) * root.view.scale : 0
            radius: Appearance.rounding.small
            color: "transparent"
            border.width: 2
            border.color: Appearance.colors.colPrimary
        }

        Repeater {
            model: root.monitorConfig.monitors.length

            delegate: Rectangle {
                id: monitorRect
                required property int index
                readonly property var monitor: root.monitorConfig.monitors[index]
                readonly property bool dragging: root.draggingIndex === index
                readonly property bool selected: root.selectedIndex === index

                visible: !monitor.disabled
                z: dragging ? 100 : selected ? 2 : 1
                x: root.view.offsetX + ((dragging ? root.dragPos.x : monitor.x) * root.view.scale)
                y: root.view.offsetY + ((dragging ? root.dragPos.y : monitor.y) * root.view.scale)
                width: root.lw(monitor) * root.view.scale
                height: root.lh(monitor) * root.view.scale
                radius: Appearance.rounding.small
                opacity: dragging ? 0.8 : 1
                color: selected ? Appearance.colors.colPrimaryContainer
                    : dragArea.containsMouse ? Appearance.colors.colSecondaryContainerHover
                    : Appearance.colors.colSecondaryContainer
                border.width: selected ? 2 : 1
                border.color: selected ? Appearance.colors.colPrimary : Appearance.colors.colLayer0Border

                Behavior on x {
                    enabled: !monitorRect.dragging
                    animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
                }
                Behavior on y {
                    enabled: !monitorRect.dragging
                    animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
                }

                Column {
                    anchors.centerIn: parent
                    spacing: 2

                    StyledText {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: monitorRect.monitor.name
                        font.pixelSize: Appearance.font.pixelSize.small
                        font.weight: Font.Medium
                        color: monitorRect.selected ? Appearance.colors.colOnPrimaryContainer : Appearance.colors.colOnSecondaryContainer
                    }
                    StyledText {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: `${monitorRect.monitor.width}x${monitorRect.monitor.height}`
                        font.pixelSize: Appearance.font.pixelSize.smaller
                        color: Appearance.colors.colSubtext
                    }
                }

                MouseArea {
                    id: dragArea
                    property point pressPoint
                    property point grabFraction // Grab point within the monitor, 0..1

                    anchors.fill: parent
                    hoverEnabled: true
                    preventStealing: true // Otherwise the settings page scrolls instead
                    cursorShape: monitorRect.dragging ? Qt.ClosedHandCursor : Qt.OpenHandCursor

                    onPressed: mouse => {
                        root.selectedIndex = monitorRect.index;
                        pressPoint = mapToItem(root, mouse.x, mouse.y);
                        grabFraction = Qt.point(mouse.x / width, mouse.y / height);
                    }
                    onPositionChanged: mouse => {
                        if (!pressed) return;
                        const p = mapToItem(root, mouse.x, mouse.y);
                        if (!monitorRect.dragging) {
                            if (Math.hypot(p.x - pressPoint.x, p.y - pressPoint.y) < 4) return;
                            root.beginDrag(monitorRect.index);
                        }
                        // Absolute cursor position, so the view rescaling at drag start doesn't shift the monitor
                        const v = root.view;
                        const m = monitorRect.monitor;
                        root.dragPos = Qt.point(((p.x - v.offsetX) / v.scale) - (grabFraction.x * root.lw(m)), ((p.y - v.offsetY) / v.scale) - (grabFraction.y * root.lh(m)));
                        root.snapPos = root.snap(monitorRect.index, root.dragPos.x, root.dragPos.y);
                    }
                    onReleased: {
                        if (monitorRect.dragging) root.endDrag();
                    }
                    onCanceled: root.cancelDrag()
                }
            }
        }
    }
}
