import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.models.hyprland

ContentPage {
    id: page
    forceWidth: true

    readonly property var borderColorRoles: ["primary", "secondary", "tertiary", "primaryContainer", "secondaryContainer", "tertiaryContainer", "layer0Border"]
    readonly property var monitor: monitorConfig.monitors[monitorCanvas.selectedIndex] ?? null
    readonly property int monitorIndex: monitorCanvas.selectedIndex
    readonly property bool monitorHdr: page.monitor?.cm === "hdr" || page.monitor?.cm === "hdredid"

    Component.onCompleted: HyprlandOptions.refresh()

    function applyIdle() {
        const idle = Config.options.hyprland.idle;
        HyprlandConfig.setIdle(idle.lock, idle.screenOff, idle.suspend);
    }

    MonitorConfigOption {
        id: monitorConfig
    }

    component IdleTimerRow: RowLayout {
        id: timerRow
        property string icon
        property string text
        property int seconds: 0
        readonly property int unit: seconds > 0 && seconds % 3600 === 0 ? 3600 : seconds % 60 === 0 ? 60 : 1
        readonly property list<var> unitOptions: [
            { displayName: Translation.tr("Seconds"), icon: "timer", value: 1 },
            { displayName: Translation.tr("Minutes"), icon: "av_timer", value: 60 },
            { displayName: Translation.tr("Hours"), icon: "schedule", value: 3600 },
        ]
        signal edited(int newSeconds)

        Layout.fillWidth: true
        Layout.leftMargin: 8
        Layout.rightMargin: 8
        spacing: 10

        OptionalMaterialSymbol {
            icon: timerRow.icon
        }
        StyledText {
            Layout.fillWidth: true
            text: timerRow.text
            color: Appearance.colors.colOnSecondaryContainer
        }
        StyledSpinBox {
            from: 0
            to: 9999
            value: timerRow.seconds / timerRow.unit
            onValueModified: timerRow.edited(value * timerRow.unit)
        }
        StyledComboBox {
            Layout.fillWidth: false
            Layout.preferredWidth: 130
            textRole: "displayName"
            model: timerRow.unitOptions
            currentIndex: timerRow.unitOptions.findIndex(o => o.value === timerRow.unit)
            onActivated: index => timerRow.edited((timerRow.seconds / timerRow.unit) * timerRow.unitOptions[index].value)
        }
    }

    ContentSection {
        icon: "monitor"
        title: Translation.tr("Displays")
        visible: monitorConfig.monitors.length > 0

        MonitorCanvas {
            id: monitorCanvas
            Layout.fillWidth: true
            enabled: !monitorConfig.confirming
            monitorConfig: monitorConfig
        }

        // Disabled monitors aren't on the canvas, so they're picked here
        ConfigSelectionArray {
            visible: monitorConfig.monitors.length > 1
            currentValue: monitorCanvas.selectedIndex
            onSelected: newValue => monitorCanvas.selectedIndex = newValue
            options: monitorConfig.monitors.map((m, i) => ({
                displayName: m.name,
                icon: m.disabled ? "desktop_access_disabled" : "desktop_windows",
                value: i
            }))
        }

        NoticeBox {
            Layout.fillWidth: true
            visible: monitorConfig.dirty || monitorConfig.confirming
            materialIcon: monitorConfig.confirming ? "timer" : "edit"
            text: monitorConfig.confirming
                ? Translation.tr("Keep these display settings? Reverting in %1 s").arg(monitorConfig.secondsLeft)
                : Translation.tr("Display changes are not applied yet")

            RippleButtonWithIcon {
                visible: !monitorConfig.confirming
                materialIcon: "undo"
                mainText: Translation.tr("Discard")
                onClicked: monitorConfig.discard()
            }
            RippleButtonWithIcon {
                visible: !monitorConfig.confirming
                materialIcon: "check"
                mainText: Translation.tr("Apply")
                onClicked: monitorConfig.apply()
            }
            RippleButtonWithIcon {
                visible: monitorConfig.confirming
                materialIcon: "undo"
                mainText: Translation.tr("Revert")
                onClicked: monitorConfig.revert()
            }
            RippleButtonWithIcon {
                visible: monitorConfig.confirming
                materialIcon: "check"
                mainText: Translation.tr("Keep")
                onClicked: monitorConfig.keep()
            }
        }

        ContentSubsection {
            title: `${page.monitor?.name ?? ""} · ${page.monitor?.description ?? ""}`

            ConfigSwitch {
                id: monitorEnabledSwitch
                function source(): bool {
                    return !(page.monitor?.disabled ?? false);
                }
                buttonIcon: "tv_off"
                text: Translation.tr("Enabled")
                // Never allow turning off the last active monitor
                enabled: !!page.monitor && (page.monitor.disabled || monitorConfig.monitors.filter(m => !m.disabled).length > 1)
                checked: source()
                onCheckedChanged: {
                    if (!page.monitor || checked === source()) return;
                    monitorConfig.update(page.monitorIndex, { disabled: !checked });
                    checked = Qt.binding(monitorEnabledSwitch.source);
                }
            }
        }

        ContentSubsection {
            title: Translation.tr("Resolution & refresh rate")

            StyledComboBox {
                id: modeComboBox
                buttonIcon: "aspect_ratio"
                readonly property list<string> modes: page.monitor?.availableModes ?? []
                model: modeComboBox.modes
                currentIndex: modeComboBox.modes.indexOf(page.monitor?.currentMode ?? "")
                onActivated: index => {
                    const mode = modeComboBox.modes[index];
                    const parts = mode.match(/(\d+)x(\d+)@([\d.]+)Hz/);
                    if (!parts) return;
                    monitorConfig.update(page.monitorIndex, {
                        currentMode: mode,
                        width: parseInt(parts[1]),
                        height: parseInt(parts[2]),
                        refreshRate: parseFloat(parts[3])
                    });
                }
            }
        }

        ContentSubsection {
            title: Translation.tr("Orientation")

            ConfigSelectionArray {
                currentValue: page.monitor?.transform ?? 0
                onSelected: newValue => monitorConfig.update(page.monitorIndex, { transform: newValue })
                options: [
                    { displayName: Translation.tr("Normal"), icon: "screen_rotation_alt", value: 0 },
                    { displayName: "90°", icon: "rotate_90_degrees_cw", value: 1 },
                    { displayName: "180°", icon: "screen_rotation", value: 2 },
                    { displayName: "270°", icon: "rotate_90_degrees_ccw", value: 3 },
                ]
            }
        }

        ConfigSpinBox {
            icon: "zoom_in"
            text: Translation.tr("Scale (%)")
            value: Math.round((page.monitor?.scale ?? 1) * 100)
            from: 50
            to: 300
            stepSize: 25
            onValueModified: {
                if (!page.monitor || value === Math.round(page.monitor.scale * 100)) return;
                monitorConfig.update(page.monitorIndex, { scale: value / 100 });
            }
        }

        ConfigRow {
            uniform: true
            ConfigSpinBox {
                icon: "swap_horiz"
                text: Translation.tr("Position X")
                value: page.monitor?.x ?? 0
                from: 0
                to: 16384
                onValueModified: {
                    if (!page.monitor || value === page.monitor.x) return;
                    monitorConfig.update(page.monitorIndex, { x: value });
                }
            }
            ConfigSpinBox {
                icon: "swap_vert"
                text: Translation.tr("Position Y")
                value: page.monitor?.y ?? 0
                from: 0
                to: 16384
                onValueModified: {
                    if (!page.monitor || value === page.monitor.y) return;
                    monitorConfig.update(page.monitorIndex, { y: value });
                }
            }
        }

        ContentSubsection {
            title: Translation.tr("HDR & color management")

            NoticeBox {
                Layout.fillWidth: true
                visible: page.monitor?.hdrSupported === null
                text: Translation.tr("Couldn't confirm this display's HDR capability from its EDID. Options are shown but may not do anything.")
            }
            NoticeBox {
                Layout.fillWidth: true
                visible: page.monitor?.hdrSupported === false
                text: Translation.tr("This display's EDID does not report HDR support, so HDR options are disabled.")
            }

            ContentSubsection {
                title: Translation.tr("Bit depth")
                ConfigSelectionArray {
                    currentValue: page.monitor?.bitdepth ?? 8
                    onSelected: newValue => monitorConfig.update(page.monitorIndex, { bitdepth: newValue })
                    options: [
                        { displayName: "8-bit", icon: "filter_8", value: 8 },
                        { displayName: "10-bit", icon: "palette", value: 10 },
                        { displayName: "12-bit", icon: "hdr_on", value: 12 },
                    ].filter(o => o.value <= (page.monitor?.maxBpc ?? 8))
                }
            }

            ContentSubsection {
                title: Translation.tr("Color management")
                StyledComboBox {
                    id: cmComboBox
                    enabled: page.monitor?.hdrSupported !== false
                    textRole: "displayName"
                    model: [
                        { displayName: Translation.tr("Auto"), icon: "auto_awesome", value: "auto" },
                        { displayName: "sRGB", icon: "light_mode", value: "srgb" },
                        { displayName: Translation.tr("Wide (P3)"), icon: "wb_iridescent", value: "wide" },
                        { displayName: "HDR", icon: "hdr_on", value: "hdr" },
                        { displayName: Translation.tr("HDR (EDID)"), icon: "hdr_auto", value: "hdredid" },
                    ]
                    currentIndex: Math.max(0, model.findIndex(o => o.value === (page.monitor?.cm ?? "auto")))
                    onActivated: index => monitorConfig.update(page.monitorIndex, { cm: cmComboBox.model[index].value })
                }
            }

            ConfigRow {
                uniform: true
                enabled: page.monitorHdr
                ConfigSpinBox {
                    icon: "brightness_6"
                    text: Translation.tr("SDR brightness (%)")
                    value: Math.round((page.monitor?.sdrBrightness ?? 1) * 100)
                    from: 10
                    to: 300
                    stepSize: 5
                    onValueModified: {
                        if (!page.monitor || value === Math.round(page.monitor.sdrBrightness * 100)) return;
                        monitorConfig.update(page.monitorIndex, { sdrBrightness: value / 100 });
                    }
                }
                ConfigSpinBox {
                    icon: "contrast"
                    text: Translation.tr("SDR saturation (%)")
                    value: Math.round((page.monitor?.sdrSaturation ?? 1) * 100)
                    from: 10
                    to: 200
                    stepSize: 5
                    onValueModified: {
                        if (!page.monitor || value === Math.round(page.monitor.sdrSaturation * 100)) return;
                        monitorConfig.update(page.monitorIndex, { sdrSaturation: value / 100 });
                    }
                }
            }
            ConfigRow {
                uniform: true
                enabled: page.monitorHdr
                ConfigSpinBox {
                    icon: "wb_twilight"
                    text: Translation.tr("SDR min (nits)")
                    value: page.monitor?.sdrMinLuminance ?? 0
                    from: 0
                    to: 100
                    onValueModified: {
                        if (!page.monitor || value === Math.round(page.monitor.sdrMinLuminance)) return;
                        monitorConfig.update(page.monitorIndex, { sdrMinLuminance: value });
                    }
                }
                ConfigSpinBox {
                    icon: "wb_sunny"
                    text: Translation.tr("SDR max (nits)")
                    value: page.monitor?.sdrMaxLuminance ?? 250
                    from: 50
                    to: 2000
                    stepSize: 10
                    onValueModified: {
                        if (!page.monitor || value === Math.round(page.monitor.sdrMaxLuminance)) return;
                        monitorConfig.update(page.monitorIndex, { sdrMaxLuminance: value });
                    }
                }
            }
            ConfigRow {
                uniform: true
                enabled: page.monitorHdr
                ConfigSpinBox {
                    icon: "nightlight"
                    text: Translation.tr("HDR min (nits)")
                    value: page.monitor?.minLuminance ?? 0
                    from: 0
                    to: 100
                    onValueModified: {
                        if (!page.monitor || value === (page.monitor.minLuminance ?? 0)) return;
                        monitorConfig.update(page.monitorIndex, { minLuminance: value });
                    }
                }
                ConfigSpinBox {
                    icon: "hdr_strong"
                    text: Translation.tr("HDR peak (nits)")
                    value: page.monitor?.maxLuminance ?? 1000
                    from: 100
                    to: 10000
                    stepSize: 50
                    onValueModified: {
                        if (!page.monitor || value === (page.monitor.maxLuminance ?? 1000)) return;
                        monitorConfig.update(page.monitorIndex, { maxLuminance: value });
                    }
                }
            }
            ConfigSpinBox {
                enabled: page.monitorHdr
                icon: "hdr_weak"
                text: Translation.tr("HDR max average (nits)")
                value: page.monitor?.maxAvgLuminance ?? 250
                from: 50
                to: 5000
                stepSize: 10
                onValueModified: {
                    if (!page.monitor || value === (page.monitor.maxAvgLuminance ?? 250)) return;
                    monitorConfig.update(page.monitorIndex, { maxAvgLuminance: value });
                }
            }
        }
    }

    ContentSection {
        icon: "auto_awesome_mosaic"
        title: Translation.tr("Layout")

        ContentSubsection {
            title: Translation.tr("Tiling layout")
            HyprOptionSelection {
                optionKey: "general:layout"
                fallback: "dwindle"
                options: [
                    { displayName: Translation.tr("Dwindle"), icon: "browse", value: "dwindle" },
                    { displayName: Translation.tr("Master"), icon: "auto_awesome_mosaic", value: "master" },
                    { displayName: Translation.tr("Scrolling"), icon: "view_carousel", value: "scrolling" },
                ]
            }
        }

        ContentSubsection {
            visible: HyprlandOptions.get("general:layout", "dwindle") === "dwindle"
            title: Translation.tr("Dwindle")

            HyprOptionSwitch {
                optionKey: "dwindle:preserve_split"
                buttonIcon: "call_split"
                text: Translation.tr("Preserve split direction")
            }
            HyprOptionSwitch {
                optionKey: "dwindle:smart_split"
                buttonIcon: "smart_toy"
                text: Translation.tr("Smart split (follow the cursor)")
            }
            HyprOptionSpinBox {
                optionKey: "dwindle:default_split_ratio"
                icon: "percent"
                text: Translation.tr("Default split ratio (x10)")
                factor: 10
                from: 2
                to: 18
            }
            ContentSubsection {
                title: Translation.tr("Force split side")
                HyprOptionSelection {
                    optionKey: "dwindle:force_split"
                    fallback: 0
                    options: [
                        { displayName: Translation.tr("Auto"), icon: "auto_mode", value: 0 },
                        { displayName: Translation.tr("Left / top"), icon: "align_horizontal_left", value: 1 },
                        { displayName: Translation.tr("Right / bottom"), icon: "align_horizontal_right", value: 2 },
                    ]
                }
            }
        }

        ContentSubsection {
            visible: HyprlandOptions.get("general:layout", "dwindle") === "master"
            title: Translation.tr("Master")

            HyprOptionSpinBox {
                optionKey: "master:mfact"
                icon: "aspect_ratio"
                text: Translation.tr("Master size (%)")
                factor: 100
                from: 10
                to: 90
                stepSize: 5
            }
            ContentSubsection {
                title: Translation.tr("New windows become")
                HyprOptionSelection {
                    optionKey: "master:new_status"
                    fallback: "slave"
                    options: [
                        { displayName: Translation.tr("Master"), icon: "star", value: "master" },
                        { displayName: Translation.tr("Slave"), icon: "view_agenda", value: "slave" },
                        { displayName: Translation.tr("Inherit"), icon: "content_copy", value: "inherit" },
                    ]
                }
            }
            ContentSubsection {
                title: Translation.tr("Master position")
                HyprOptionSelection {
                    optionKey: "master:orientation"
                    fallback: "left"
                    options: [
                        { displayName: Translation.tr("Left"), icon: "align_horizontal_left", value: "left" },
                        { displayName: Translation.tr("Right"), icon: "align_horizontal_right", value: "right" },
                        { displayName: Translation.tr("Top"), icon: "align_vertical_top", value: "top" },
                        { displayName: Translation.tr("Bottom"), icon: "align_vertical_bottom", value: "bottom" },
                        { displayName: Translation.tr("Center"), icon: "align_horizontal_center", value: "center" },
                    ]
                }
            }
        }
    }

    ContentSection {
        icon: "keyboard"
        title: Translation.tr("Input")

        ContentSubsection {
            title: Translation.tr("Keyboard")

            ConfigRow {
                uniform: true
                HyprOptionText {
                    optionKey: "input:kb_layout"
                    placeholderText: Translation.tr("Layout, e.g. us,de")
                }
                HyprOptionText {
                    optionKey: "input:kb_variant"
                    placeholderText: Translation.tr("Variant, e.g. intl,dvorak")
                }
            }
            HyprOptionText {
                optionKey: "input:kb_options"
                placeholderText: Translation.tr("Options, e.g. caps:escape,grp:alt_shift_toggle")
            }
            HyprOptionSwitch {
                optionKey: "input:numlock_by_default"
                buttonIcon: "numbers"
                text: Translation.tr("Numlock by default")
            }
            ConfigRow {
                uniform: true
                HyprOptionSpinBox {
                    optionKey: "input:repeat_delay"
                    icon: "keyboard_return"
                    text: Translation.tr("Repeat delay (ms)")
                    from: 100
                    to: 1000
                    stepSize: 10
                }
                HyprOptionSpinBox {
                    optionKey: "input:repeat_rate"
                    icon: "speed"
                    text: Translation.tr("Repeat rate")
                    from: 10
                    to: 100
                }
            }
        }

        ContentSubsection {
            title: Translation.tr("Focus follows mouse")
            HyprOptionSelection {
                optionKey: "input:follow_mouse"
                fallback: 1
                options: [
                    { displayName: Translation.tr("Disabled"), icon: "block", value: 0 },
                    { displayName: Translation.tr("Full"), icon: "open_with", value: 1 },
                    { displayName: Translation.tr("Loose"), icon: "drag_pan", value: 2 },
                    { displayName: Translation.tr("Explicit"), icon: "ads_click", value: 3 },
                ]
            }
        }

        ContentSubsection {
            title: Translation.tr("Mouse")

            HyprOptionSpinBox {
                optionKey: "input:sensitivity"
                icon: "speed"
                text: Translation.tr("Pointer sensitivity (x10)")
                factor: 10
                from: -10
                to: 10
            }
            HyprOptionSwitch {
                optionKey: "input:force_no_accel"
                buttonIcon: "mouse"
                text: Translation.tr("Disable acceleration (raw input)")
            }
            HyprOptionSwitch {
                optionKey: "input:left_handed"
                buttonIcon: "front_hand"
                text: Translation.tr("Left-handed buttons")
            }
            HyprOptionSwitch {
                optionKey: "misc:middle_click_paste"
                buttonIcon: "content_paste"
                text: Translation.tr("Middle click paste")
            }
            ContentSubsection {
                title: Translation.tr("Acceleration profile")
                HyprOptionSelection {
                    optionKey: "input:accel_profile"
                    fallback: ""
                    options: [
                        { displayName: Translation.tr("Default"), icon: "settings_backup_restore", value: "" },
                        { displayName: Translation.tr("Flat"), icon: "horizontal_rule", value: "flat" },
                        { displayName: Translation.tr("Adaptive"), icon: "show_chart", value: "adaptive" },
                    ]
                }
            }
        }

        ContentSubsection {
            title: Translation.tr("Touchpad")

            HyprOptionSwitch {
                optionKey: "input:touchpad:natural_scroll"
                buttonIcon: "swap_vert"
                text: Translation.tr("Natural scroll")
            }
            HyprOptionSwitch {
                optionKey: "input:touchpad:disable_while_typing"
                buttonIcon: "keyboard_hide"
                text: Translation.tr("Disable while typing")
            }
            HyprOptionSwitch {
                optionKey: "input:touchpad:clickfinger_behavior"
                buttonIcon: "touch_app"
                text: Translation.tr("Click by finger count (1 = left, 2 = right, 3 = middle)")
            }
            HyprOptionSwitch {
                optionKey: "input:touchpad:tap-to-click"
                buttonIcon: "touch_app"
                text: Translation.tr("Tap to click")
            }
            HyprOptionSwitch {
                optionKey: "input:touchpad:tap-and-drag"
                buttonIcon: "drag_pan"
                text: Translation.tr("Tap and drag")
            }
            HyprOptionSwitch {
                optionKey: "input:touchpad:middle_button_emulation"
                buttonIcon: "mouse"
                text: Translation.tr("Middle button emulation")
            }
            HyprOptionSpinBox {
                optionKey: "input:touchpad:scroll_factor"
                icon: "swipe"
                text: Translation.tr("Scroll factor (x10)")
                factor: 10
                from: 1
                to: 30
            }
        }
    }

    ContentSection {
        icon: "timer"
        title: Translation.tr("Idle")

        StyledText {
            Layout.fillWidth: true
            Layout.leftMargin: 8
            wrapMode: Text.Wrap
            color: Appearance.colors.colSubtext
            font.pixelSize: Appearance.font.pixelSize.small
            text: Translation.tr("Written to hypridle.conf; 0 disables the step.")
        }
        IdleTimerRow {
            icon: "lock_clock"
            text: Translation.tr("Lock screen")
            seconds: Config.options.hyprland.idle.lock
            onEdited: newSeconds => {
                Config.options.hyprland.idle.lock = newSeconds;
                page.applyIdle();
            }
        }
        IdleTimerRow {
            icon: "monitor"
            text: Translation.tr("Screen off")
            seconds: Config.options.hyprland.idle.screenOff
            onEdited: newSeconds => {
                Config.options.hyprland.idle.screenOff = newSeconds;
                page.applyIdle();
            }
        }
        IdleTimerRow {
            icon: "bedtime"
            text: Translation.tr("Suspend")
            seconds: Config.options.hyprland.idle.suspend
            onEdited: newSeconds => {
                Config.options.hyprland.idle.suspend = newSeconds;
                page.applyIdle();
            }
        }
    }

    ContentSection {
        icon: "deblur"
        title: Translation.tr("Decoration")

        ConfigRow {
            uniform: true
            HyprOptionSpinBox {
                optionKey: "decoration:rounding"
                icon: "rounded_corner"
                text: Translation.tr("Rounding")
                from: 0
                to: 30
            }
            HyprOptionSpinBox {
                optionKey: "general:border_size"
                icon: "border_outer"
                text: Translation.tr("Border size")
                from: 0
                to: 10
            }
        }
        ConfigRow {
            uniform: true
            HyprOptionSpinBox {
                optionKey: "general:gaps_in"
                icon: "margin"
                text: Translation.tr("Gaps in")
                from: 0
                to: 40
            }
            HyprOptionSpinBox {
                optionKey: "general:gaps_out"
                icon: "open_in_full"
                text: Translation.tr("Gaps out")
                from: 0
                to: 60
            }
        }
        ConfigRow {
            uniform: true
            HyprOptionSpinBox {
                optionKey: "decoration:active_opacity"
                icon: "opacity"
                text: Translation.tr("Active opacity (%)")
                factor: 100
                from: 10
                to: 100
                stepSize: 5
            }
            HyprOptionSpinBox {
                optionKey: "decoration:inactive_opacity"
                icon: "opacity"
                text: Translation.tr("Inactive opacity (%)")
                factor: 100
                from: 10
                to: 100
                stepSize: 5
            }
        }

        ContentSubsection {
            title: Translation.tr("Blur")

            HyprOptionSwitch {
                optionKey: "decoration:blur:enabled"
                buttonIcon: "blur_on"
                text: Translation.tr("Enable")
            }
            ConfigRow {
                uniform: true
                HyprOptionSpinBox {
                    optionKey: "decoration:blur:size"
                    icon: "blur_circular"
                    text: Translation.tr("Size")
                    from: 1
                    to: 20
                }
                HyprOptionSpinBox {
                    optionKey: "decoration:blur:passes"
                    icon: "layers"
                    text: Translation.tr("Passes")
                    from: 1
                    to: 6
                }
            }
            ConfigRow {
                uniform: true
                HyprOptionSpinBox {
                    optionKey: "decoration:blur:noise"
                    icon: "grain"
                    text: Translation.tr("Noise (%)")
                    factor: 100
                    from: 0
                    to: 50
                }
                HyprOptionSpinBox {
                    optionKey: "decoration:blur:vibrancy"
                    icon: "palette"
                    text: Translation.tr("Vibrancy (%)")
                    factor: 100
                    from: 0
                    to: 100
                    stepSize: 5
                }
            }
        }

        ContentSubsection {
            title: Translation.tr("Shadows & dimming")

            ConfigRow {
                uniform: true
                HyprOptionSwitch {
                    optionKey: "decoration:shadow:enabled"
                    buttonIcon: "shadow"
                    text: Translation.tr("Window shadows")
                }
                HyprOptionSpinBox {
                    optionKey: "decoration:shadow:range"
                    icon: "blur_on"
                    text: Translation.tr("Range")
                    from: 0
                    to: 50
                }
            }
            ConfigRow {
                uniform: true
                HyprOptionSwitch {
                    optionKey: "decoration:dim_inactive"
                    buttonIcon: "brightness_low"
                    text: Translation.tr("Dim inactive windows")
                }
                HyprOptionSpinBox {
                    optionKey: "decoration:dim_strength"
                    icon: "contrast"
                    text: Translation.tr("Strength (%)")
                    factor: 100
                    from: 0
                    to: 100
                    stepSize: 5
                }
            }
        }

        ContentSubsection {
            title: Translation.tr("Border colors")
            tooltip: Translation.tr("Picked from the wallpaper palette and updated when it changes.\nWhen off, the colors from hyprland/colors.lua apply.")

            ConfigSwitch {
                buttonIcon: "format_paint"
                text: Translation.tr("Custom border colors")
                checked: Config.options.hyprland.borderColor.enable
                onCheckedChanged: {
                    if (checked === Config.options.hyprland.borderColor.enable) return;
                    Config.options.hyprland.borderColor.enable = checked;
                    if (checked) HyprlandConfig.applyBorderColors();
                    else HyprlandConfig.resetBorderColors();
                }
            }
            ColumnLayout {
                Layout.fillWidth: true
                visible: Config.options.hyprland.borderColor.enable
                spacing: 4

                ColorSelectionArray {
                    icon: "border_color"
                    text: Translation.tr("Active border")
                    options: page.borderColorRoles
                    currentValue: Config.options.hyprland.borderColor.activeRole
                    onSelected: newValue => {
                        Config.options.hyprland.borderColor.activeRole = newValue;
                        HyprlandConfig.applyBorderColors();
                    }
                }
                ColorSelectionArray {
                    icon: "border_style"
                    text: Translation.tr("Inactive border")
                    options: page.borderColorRoles
                    currentValue: Config.options.hyprland.borderColor.inactiveRole
                    onSelected: newValue => {
                        Config.options.hyprland.borderColor.inactiveRole = newValue;
                        HyprlandConfig.applyBorderColors();
                    }
                }
                ConfigRow {
                    uniform: true
                    ConfigSpinBox {
                        icon: "opacity"
                        text: Translation.tr("Active opacity (%)")
                        value: Math.round(Config.options.hyprland.borderColor.activeOpacity * 100)
                        from: 0
                        to: 100
                        stepSize: 5
                        onValueModified: {
                            if (value === Math.round(Config.options.hyprland.borderColor.activeOpacity * 100)) return;
                            Config.options.hyprland.borderColor.activeOpacity = value / 100;
                            HyprlandConfig.applyBorderColors();
                        }
                    }
                    ConfigSpinBox {
                        icon: "opacity"
                        text: Translation.tr("Inactive opacity (%)")
                        value: Math.round(Config.options.hyprland.borderColor.inactiveOpacity * 100)
                        from: 0
                        to: 100
                        stepSize: 5
                        onValueModified: {
                            if (value === Math.round(Config.options.hyprland.borderColor.inactiveOpacity * 100)) return;
                            Config.options.hyprland.borderColor.inactiveOpacity = value / 100;
                            HyprlandConfig.applyBorderColors();
                        }
                    }
                }
            }
        }
    }

    ContentSection {
        icon: "animation"
        title: Translation.tr("Animations")

        HyprOptionSwitch {
            optionKey: "animations:enabled"
            buttonIcon: "check"
            text: Translation.tr("Enable")
        }
        ContentSubsection {
            title: Translation.tr("Preset")
            ConfigSelectionArray {
                currentValue: Config.options.hyprland.animations.preset
                onSelected: newValue => {
                    Config.options.hyprland.animations.preset = newValue;
                    HyprlandConfig.setAnimPreset(newValue);
                }
                options: [
                    { displayName: Translation.tr("Normal"), icon: "animation", value: "normal" },
                    { displayName: Translation.tr("Elastic"), icon: "move_selection_right", value: "fast" },
                    { displayName: Translation.tr("Niri-like"), icon: "mobiledata_arrows", value: "niri" },
                ]
            }
        }
    }

    ContentSection {
        icon: "pan_tool"
        title: Translation.tr("Windows & cursor")

        HyprOptionSwitch {
            optionKey: "general:resize_on_border"
            buttonIcon: "open_in_full"
            text: Translation.tr("Resize windows by dragging their borders")
        }
        HyprOptionSpinBox {
            optionKey: "general:extend_border_grab_area"
            icon: "border_outer"
            text: Translation.tr("Border grab area (px)")
            from: 0
            to: 60
        }
        HyprOptionSwitch {
            optionKey: "general:allow_tearing"
            buttonIcon: "sports_esports"
            text: Translation.tr("Allow tearing (lower latency in games)")
        }
        HyprOptionSwitch {
            optionKey: "misc:focus_on_activate"
            buttonIcon: "center_focus_strong"
            text: Translation.tr("Focus windows that request activation")
        }
        HyprOptionSwitch {
            optionKey: "misc:enable_swallow"
            buttonIcon: "call_merge"
            text: Translation.tr("Window swallowing (terminal hides behind launched apps)")
        }
        HyprOptionSwitch {
            optionKey: "misc:animate_manual_resizes"
            buttonIcon: "animation"
            text: Translation.tr("Animate manual resizes")
        }
        HyprOptionSwitch {
            optionKey: "group:auto_group"
            buttonIcon: "tab_group"
            text: Translation.tr("Auto-group new windows into the focused group")
        }

        ContentSubsection {
            title: Translation.tr("Cursor")

            HyprOptionSpinBox {
                optionKey: "cursor:inactive_timeout"
                icon: "hourglass_empty"
                text: Translation.tr("Hide after inactivity (s, 0 = never)")
                from: 0
                to: 60
            }
            HyprOptionSwitch {
                optionKey: "cursor:hide_on_key_press"
                buttonIcon: "keyboard_hide"
                text: Translation.tr("Hide while typing")
            }
            ContentSubsection {
                title: Translation.tr("Hardware cursor")
                HyprOptionSelection {
                    optionKey: "cursor:no_hardware_cursors"
                    fallback: 2
                    options: [
                        { displayName: Translation.tr("Auto"), icon: "auto_mode", value: 2 },
                        { displayName: Translation.tr("On"), icon: "check_circle", value: 0 },
                        { displayName: Translation.tr("Off"), icon: "block", value: 1 },
                    ]
                }
            }
            ContentSubsection {
                title: Translation.tr("Move cursor to the focused workspace")
                HyprOptionSelection {
                    optionKey: "cursor:warp_on_change_workspace"
                    fallback: 0
                    options: [
                        { displayName: Translation.tr("Off"), icon: "block", value: 0 },
                        { displayName: Translation.tr("On"), icon: "check_circle", value: 1 },
                        { displayName: Translation.tr("Force"), icon: "bolt", value: 2 },
                    ]
                }
            }
        }
    }

    ContentSection {
        icon: "tune"
        title: Translation.tr("Misc")

        ContentSubsection {
            title: Translation.tr("Variable refresh rate")
            HyprOptionSelection {
                optionKey: "misc:vrr"
                fallback: 0
                options: [
                    { displayName: Translation.tr("Off"), icon: "block", value: 0 },
                    { displayName: Translation.tr("On"), icon: "check_circle", value: 1 },
                    { displayName: Translation.tr("Fullscreen only"), icon: "fullscreen", value: 2 },
                ]
            }
        }
        ContentSubsection {
            title: Translation.tr("Direct scanout (fullscreen apps)")
            HyprOptionSelection {
                optionKey: "render:direct_scanout"
                fallback: 0
                options: [
                    { displayName: Translation.tr("Off"), icon: "block", value: 0 },
                    { displayName: Translation.tr("On"), icon: "check_circle", value: 1 },
                    { displayName: Translation.tr("Auto"), icon: "auto_mode", value: 2 },
                ]
            }
        }
        HyprOptionSwitch {
            optionKey: "xwayland:force_zero_scaling"
            buttonIcon: "zoom_out_map"
            text: Translation.tr("XWayland: don't scale (sharp apps)")
        }
        HyprOptionSwitch {
            optionKey: "misc:close_special_on_empty"
            buttonIcon: "close_fullscreen"
            text: Translation.tr("Close special workspace when it becomes empty")
        }
        HyprOptionSwitch {
            optionKey: "binds:workspace_back_and_forth"
            buttonIcon: "swap_horiz"
            text: Translation.tr("Switching to the current workspace goes back")
        }
        HyprOptionSwitch {
            optionKey: "binds:allow_workspace_cycles"
            buttonIcon: "cached"
            text: Translation.tr("Allow workspace cycles")
        }
        HyprOptionSwitch {
            optionKey: "misc:mouse_move_enables_dpms"
            buttonIcon: "mouse"
            text: Translation.tr("Mouse wakes the screen")
        }
        HyprOptionSwitch {
            optionKey: "misc:key_press_enables_dpms"
            buttonIcon: "keyboard"
            text: Translation.tr("Keys wake the screen")
        }
        HyprOptionSwitch {
            optionKey: "misc:disable_hyprland_logo"
            buttonIcon: "hide_image"
            text: Translation.tr("Hide the Hyprland logo")
        }
        HyprOptionSwitch {
            optionKey: "misc:disable_splash_rendering"
            buttonIcon: "subtitles_off"
            text: Translation.tr("Hide the splash text")
        }
    }

    ContentSection {
        icon: "app_registration"
        title: Translation.tr("Autostart apps")

        AutostartApps {}
    }
}
