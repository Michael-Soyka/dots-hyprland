# Applies wallpaper-generated Material You colors to the Blender theme.
# Linked into ~/.config/blender/<version>/scripts/startup by blender-set-colors.sh
import json
import os

import bpy

STATE_HOME = os.environ.get("XDG_STATE_HOME") or os.path.expanduser("~/.local/state")
COLORS_PATH = os.path.join(STATE_HOME, "quickshell/user/generated/blender/colors.json")
POLL_INTERVAL = 1.0

WIDGET_DEFAULTS = {
    "outline": "outline_variant",
    "outline_sel": "outline_variant",
    "inner": "surface_container_highest",
    "inner_sel": "primary",
    "text": "on_surface",
    "text_sel": "on_primary",
}

SPACE_DEFAULTS = {
    "back": "surface_container",
    "header": "surface_container",
    "text": "on_surface",
    "text_hi": "on_surface",
    "gradients.high_gradient": "surface_container_high",
    "gradients.gradient": "surface_container",
}

# Applied after defaults; missing paths are skipped
OVERRIDES = {
    "user_interface.wcol_text.inner": "surface_container_low",
    "user_interface.wcol_text.inner_sel": "surface_container_lowest",
    "user_interface.wcol_text.text_sel": "on_surface",
    "user_interface.wcol_text.item": "primary",
    "user_interface.wcol_num.inner_sel": "surface_container_low",
    "user_interface.wcol_num.text_sel": "on_surface",
    "user_interface.wcol_num.item": "primary",
    "user_interface.wcol_numslider.inner_sel": "surface_container_low",
    "user_interface.wcol_numslider.text_sel": "on_surface",
    "user_interface.wcol_numslider.item": "primary_container",
    "user_interface.wcol_option.item": "on_primary",
    "user_interface.wcol_box.inner": "surface_container_low",
    "user_interface.wcol_box.inner_sel": "surface_container_highest",
    "user_interface.wcol_box.text_sel": "on_surface",
    "user_interface.wcol_menu_back.inner": "surface_container",
    "user_interface.wcol_menu_back.text": "on_surface_variant",
    "user_interface.wcol_menu_back.item": "on_surface",
    "user_interface.wcol_pie_menu.inner": "surface_container",
    "user_interface.wcol_pie_menu.text": "on_surface_variant",
    "user_interface.wcol_pie_menu.item": "on_surface",
    "user_interface.wcol_tooltip.inner": "surface_container_high",
    "user_interface.wcol_tooltip.item": "on_surface",
    "user_interface.wcol_menu_item.inner_sel": "secondary_container",
    "user_interface.wcol_menu_item.text_sel": "on_secondary_container",
    "user_interface.wcol_list_item.inner_sel": "secondary_container",
    "user_interface.wcol_list_item.text_sel": "on_secondary_container",
    "user_interface.wcol_pulldown.inner_sel": "secondary_container",
    "user_interface.wcol_pulldown.text_sel": "on_secondary_container",
    "user_interface.wcol_tab.inner": "surface_container_low",
    "user_interface.wcol_tab.inner_sel": "surface_container_high",
    "user_interface.wcol_tab.outline": "surface_container_low",
    "user_interface.wcol_tab.outline_sel": "surface_container_high",
    "user_interface.wcol_tab.text": "on_surface_variant",
    "user_interface.wcol_tab.text_sel": "on_surface",
    "user_interface.wcol_toolbar_item.inner": "surface_container",
    "user_interface.wcol_scroll.inner": "surface_container_low",
    "user_interface.wcol_scroll.item": "outline",
    "user_interface.wcol_progress.item": "primary",
    "user_interface.editor_border": "surface_container_lowest",
    "user_interface.editor_outline_active": "primary",
    "user_interface.panel_header": "surface_container_high",
    "user_interface.panel_back": "surface_container_high",
    "user_interface.panel_title": "on_surface",
    "user_interface.panel_text": "on_surface",
    "user_interface.panel_active": "primary",
    "user_interface.widget_text_cursor": "primary",
    "user_interface.link": "primary",
    "regions.asset_shelf.back": "surface_container",
    "regions.asset_shelf.header_back": "surface_container_low",
    "regions.channels.back": "surface_container_low",
    "regions.channels.text": "on_surface_variant",
    "regions.channels.text_selected": "primary",
    "regions.scrubbing.back": "surface_container_low",
    "regions.scrubbing.text": "on_surface_variant",
    "regions.sidebars.back": "surface_container",
    "regions.sidebars.tab_back": "surface_container_low",
    "common.anim.playhead": "primary",
    "topbar.space.back": "surface_container_lowest",
    "topbar.space.header": "surface_container_lowest",
    "statusbar.space.back": "surface_container_lowest",
    "statusbar.space.header": "surface_container_lowest",
    "node_editor.space.back": "surface_container_lowest",
    "node_editor.space.header": "surface_container_lowest",
    "node_editor.grid": "surface_container_high",
    "node_editor.node_backdrop": "surface_container_high",
    "node_editor.wire_inner": "outline",
    "node_editor.frame_node": "surface_container",
    "sequence_editor.space.back": "surface_container_lowest",
    "outliner.space.back": "surface_container_low",
    "outliner.space.header": "surface_container_low",
    "outliner.match": "tertiary",
    "outliner.selected_highlight": "secondary_container",
    "outliner.active": "primary_container",
    "file_browser.space.back": "surface_container_low",
    "spreadsheet.space.back": "surface_container_low",
    "info.space.back": "surface_container_low",
    "properties.match": "primary",
    "preferences.match": "primary",
    "view_3d.grid": "outline_variant",
    "view_3d.grid_major": "outline_variant",
    "text_editor.space.back": "surface_container_low",
    "text_editor.line_numbers": "outline",
    "text_editor.line_numbers_background": "surface_container_lowest",
    "text_editor.selected_text": "secondary_container",
    "text_editor.cursor": "primary",
    "text_editor.syntax_builtin": "primary",
    "text_editor.syntax_symbols": "on_surface_variant",
    "text_editor.syntax_special": "secondary",
    "text_editor.syntax_preprocessor": "tertiary",
    "text_editor.syntax_reserved": "tertiary",
    "text_editor.syntax_comment": "outline",
    "text_editor.syntax_string": "secondary",
    "text_editor.syntax_numbers": "tertiary",
    "console.space.back": "surface_container_low",
    "console.line_output": "primary",
    "console.line_input": "on_surface",
    "console.line_info": "tertiary",
    "console.line_error": "error",
    "console.cursor": "primary",
    "console.select": "primary",
}

_last_mtime = None


def hex_to_rgb(value):
    value = value.lstrip("#")
    rgb = tuple(int(value[i:i + 2], 16) / 255 for i in (0, 2, 4))
    return rgb


def set_color(owner, path, rgb):
    *parents, name = path.split(".")
    for parent in parents:
        owner = getattr(owner, parent, None)
        if owner is None:
            return
    current = getattr(owner, name, None)
    if current is None:
        return
    # Keep the theme's own alpha
    setattr(owner, name, (*rgb, current[3]) if len(current) == 4 else rgb)


def build_mapping(theme):
    mapping = {}
    for prop in theme.bl_rna.properties:
        if prop.type != "POINTER":
            continue
        if hasattr(getattr(theme, prop.identifier), "space"):
            for field, role in SPACE_DEFAULTS.items():
                mapping[f"{prop.identifier}.space.{field}"] = role
    for prop in theme.user_interface.bl_rna.properties:
        if prop.identifier.startswith("wcol_") and prop.identifier != "wcol_state":
            for field, role in WIDGET_DEFAULTS.items():
                mapping[f"user_interface.{prop.identifier}.{field}"] = role
    mapping.update(OVERRIDES)
    return mapping


def apply_palette():
    with open(COLORS_PATH) as file:
        palette = {name: hex_to_rgb(value) for name, value in json.load(file).items()}

    theme = bpy.context.preferences.themes[0]
    for path, role in build_mapping(theme).items():
        if role in palette:
            set_color(theme, path, palette[role])

    for window in bpy.context.window_manager.windows:
        for area in window.screen.areas:
            area.tag_redraw()


def poll():
    global _last_mtime
    try:
        mtime = os.stat(COLORS_PATH).st_mtime_ns
    except FileNotFoundError:
        return POLL_INTERVAL
    if mtime != _last_mtime:
        _last_mtime = mtime
        apply_palette()
    return POLL_INTERVAL


def register():
    if bpy.app.background or bpy.app.timers.is_registered(poll):
        return
    bpy.app.timers.register(poll, first_interval=0.5, persistent=True)


def unregister():
    if bpy.app.timers.is_registered(poll):
        bpy.app.timers.unregister(poll)
