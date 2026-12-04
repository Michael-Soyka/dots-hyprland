import qs.services

/**
 * Spin box for a Hyprland option. The spin box holds integers, so `factor`
 * scales fractional options (e.g. 100 shows 0.55 as 55).
 */
ConfigSpinBox {
    id: root

    required property string optionKey
    property real factor: 1
    property real fallback: 0

    readonly property bool loaded: HyprlandOptions.values[root.optionKey] !== undefined
    readonly property real current: Number(HyprlandOptions.get(root.optionKey, root.fallback))

    enabled: root.loaded
    value: Math.round(root.current * root.factor)
    onValueChanged: {
        // Clamping to `from`/`to` before load must not be written back
        if (!root.loaded || value === Math.round(root.current * root.factor)) return;
        HyprlandOptions.apply(root.optionKey, value / root.factor);
    }
}
