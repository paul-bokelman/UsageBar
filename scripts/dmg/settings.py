# dmgbuild settings for the UsageBar installer DMG; see scripts/make-dmg.sh.
# Values come in through `dmgbuild -D key=value`: app, background, icon.
import os

app = defines["app"]  # noqa: F821 (dmgbuild injects `defines`)
app_name = os.path.basename(app)

# Read-write: make-dmg.sh patches the background bookmark on the mounted volume, then
# converts to a compressed read-only image itself
format = "UDRW"
filesystem = "HFS+"
size = None

files = [app]
symlinks = {"Applications": "/Applications"}
icon = defines.get("icon")  # noqa: F821 (volume icon)

# Background is 640x400 points; the window adds 32pt for its title bar. Positions are icon
# centers in background coordinates; background.html draws the arrow and label pills around them.
background = defines["background"]  # noqa: F821
window_rect = ((200, 160), (640, 432))
default_view = "icon-view"
show_status_bar = False
show_tab_view = False
show_toolbar = False
show_pathbar = False
show_sidebar = False
show_icon_preview = False

icon_size = 128
text_size = 13
arrange_by = None
label_pos = "bottom"
icon_locations = {
    app_name: (170, 200),
    "Applications": (470, 200),
}
hide_extension = [app_name]
