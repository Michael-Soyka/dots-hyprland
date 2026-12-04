import qs.services

/**
 * Spin box for a Hyprland option. The spin box holds integers, so `factor`
 * scales fractional options (e.g. 100 shows 0.55 as 55).
 * Writes only on user edits: clamping to `from`/`to` must never reach the config.
 */
ConfigSpinBox {
    id: root

    required property string optionKey
    property real factor: 1
    property real fallback: 0

    enabled: HyprlandOptions.values[root.optionKey] !== undefined
    value: Math.round(Number(HyprlandOptions.get(root.optionKey, root.fallback)) * root.factor)
    onValueModified: HyprlandOptions.apply(root.optionKey, root.value / root.factor)
}
