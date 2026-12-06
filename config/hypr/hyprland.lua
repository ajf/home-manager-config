-- Hyprland Configuration
-- https://wiki.hypr.land/Configuring/

-- ==================
-- STARTUP APPS
-- ==================
-- Run a tray app once DMS's StatusNotifierWatcher is on the bus. DMS starts a
-- couple of seconds after the compositor, and the Electron apps (1Password,
-- Signal) look for the watcher once, at startup: launched before it exists they
-- never register an icon, and never retry. Waits at most 30s, so a broken tray
-- delays nothing for long; the extra second lets the host register too.
local function after_tray(cmd)
    hl.exec_cmd("sh -c 'i=0; until busctl --user status org.kde.StatusNotifierWatcher >/dev/null 2>&1 || [ $i -ge 60 ]; do i=$((i+1)); sleep 0.5; done; sleep 1; exec " .. cmd .. "'")
end

-- Whether a binary is on PATH (os.execute returns true or 0 on success,
-- depending on the Lua flavour).
local function installed(bin)
    local ok = os.execute("command -v " .. bin .. " >/dev/null 2>&1")
    return ok == true or ok == 0
end

hl.on("hyprland.start", function()
    hl.exec_cmd("dbus-update-activation-environment --systemd --all")
    hl.exec_cmd("systemctl --user start hyprland-session.target")
    after_tray("1password --silent")
    -- Tray-only autostarts. Each was verified to register a StatusNotifierItem
    -- without mapping a window, so none of them flashes a window on login:
    -- Signal needs the flag, the other two do it by default.
    --
    -- Cider is deliberately NOT here. It cannot start hidden: there is no
    -- --hidden/--start-in-tray flag in its asar, spa-config.yml has only
    -- closeToTray (no start-minimized key), and window_state.json persists
    -- size and position but no hidden state. The only way to land it in the
    -- tray is to let the window map and then close it, which means several
    -- seconds of visible window on every login -- not worth it for a music
    -- player. closeToTray keeps it resident once opened by hand.
    -- Only where installed: dotfiles.signal = false drops the package.
    if installed("signal-desktop") then
        after_tray("signal-desktop --start-in-tray")
    end
    -- Tailscale tray. Local operator access lets its menu bring the tunnel
    -- up and down without asking for root.
    -- Only where installed: dotfiles.tailscaleTray = false drops the package.
    if installed("tail-tray") then
        after_tray("tail-tray")
    end
    -- iPhone bridge. tether-gtk is the tray client and spawns tetherd itself
    -- when none is running, so there is no separate daemon to start -- see the
    -- comments in the package's own tetherd.service. The binary comes from the
    -- system closure (NixOS), not from this repo.
    after_tray("tether-gtk")
    -- hypridle runs as a systemd user unit (see modules/linux.nix)
    -- polkit agent handled by home-manager (services.hyprpolkitagent)
    hl.exec_cmd("hyprsunset -t 4500")
    -- Quake terminal, parked on the special:quake workspace by its window rule
    -- below; SUPER+grave shows and hides it.
    -- Respawned when it exits (Ctrl+D, `exit`), or the next SUPER+grave would
    -- toggle an empty workspace; the pause keeps a failing launch from spinning.
    hl.exec_cmd("sh -c 'while :; do ghostty --class=io.quake.terminal --gtk-single-instance=false; sleep 1; done'")
    hl.exec_cmd("wl-paste --watch cliphist store")
    -- The editor. Sync does not need it open: where dotfiles.obsidianSync is on
    -- the headless client ships the vault (see modules/obsidian-sync.nix). Only
    -- where installed: dotfiles.obsidianApp = false drops the package.
    if installed("obsidian") then
        hl.exec_cmd("obsidian")
    end
end)

-- ==================
-- ENVIRONMENT VARIABLES
-- ==================
-- GPU/driver-specific env (LIBVA_DRIVER_NAME etc.) is machine-local: the
-- identity repo's gpu.nix exports it via ~/.config/uwsm/env, which uwsm
-- sources before launching the compositor.

-- Without a theme Qt auto-picks gtk3, whose in-process file chooser aborts
-- on missing GSettings schemas (Okular SIGABRT on Open). The portal theme
-- ships with qtbase and delegates dialogs to xdg-desktop-portal-gtk.
hl.env("QT_QPA_PLATFORMTHEME", "xdgdesktopportal")

-- ==================
-- XWAYLAND
-- ==================
-- On a fractionally scaled output (eDP-1 runs at 1.25) Hyprland renders X11
-- clients at scale 1 and then upscales the finished surface, resampling
-- glyphs that were already rasterized -- text comes out grainy with uneven
-- kerning. force_zero_scaling hands XWayland the native pixel grid instead,
-- so those clients rasterize at full density and nothing is stretched.
--
-- The tradeoff is that X11 clients no longer learn the output scale and lay
-- out too small; each one needs its toolkit told by hand. VLC is the only
-- XWayland client here and carries QT_SCALE_FACTOR in its wrapper -- see
-- vlc' in the dotfiles' modules/linux.nix. Anything X11 added later will
-- need the same treatment.
--
-- This is a no-op on outputs at scale 1, where there is no upscale to avoid.
hl.config({
    xwayland = {
        force_zero_scaling = true,
    },
})

-- ==================
-- INPUT CONFIG
-- ==================
hl.config({
    input = {
        kb_layout          = "us",
        numlock_by_default = true,
        kb_options         = "caps:ctrl_modifier",
        -- input.natural_scroll covers mice; the touchpad has its own knob
        -- and does not inherit it.
        natural_scroll     = true,
        touchpad = {
            natural_scroll = true,
            -- macOS-style clicking: one finger anywhere = left, two = right
            -- (three = middle, which macOS lacks). The alternative,
            -- button-areas, splits the bottom strip into fixed left/right
            -- zones whose boundary libinput does not let you move.
            -- Also makes physical clicks agree with taps, since tap_to_click
            -- already right-clicks on a two-finger tap.
            clickfinger_behavior = true,
        },
    },
})

hl.device({
    name           = "logitech-mx-master-3-1",
    natural_scroll = true,
})

-- Moonlander (QMK): the firmware owns its own caps mapping, so the global
-- caps:ctrl_modifier must not be layered on top of it. Empty kb_options
-- overrides the global value for this device only.
--
-- Two blocks because the board exposes two typing endpoints: the 6KRO boot
-- keyboard (interface 1.0) and the NKRO one (interface 1.2). Both report
-- `keyboard` to libinput and both would otherwise inherit the global options.
-- Its System Control and Consumer Control nodes send power and media keys
-- rather than characters, so they need nothing.
hl.device({
    name       = "zsa-technology-labs-moonlander-mark-i",
    kb_options = "",
})

hl.device({
    name       = "zsa-technology-labs-moonlander-mark-i-keyboard",
    kb_options = "",
})

-- ==================
-- GESTURES
-- ==================
-- Three-finger horizontal swipe changes workspace, as on macOS. This is
-- Hyprland 0.49+'s gesture system, not the old gestures:workspace_swipe
-- block. The swipe animates live and follows the finger, so it tracks the
-- workspace under your hand rather than firing once at the end.
hl.gesture({
    fingers   = 3,
    direction = "horizontal",
    action    = "workspace",
})

-- Swipe sensitivity. distance is the finger travel (px) for a full workspace
-- change, so lower is more sensitive -- 300 is the default and felt like a lot
-- of trackpad. cancel_ratio is how far through you must get for it to commit
-- rather than snap back; 0.5 default, lowered to match.
hl.config({
    gestures = {
        workspace_swipe_distance     = 180,
        workspace_swipe_cancel_ratio = 0.35,
    },
})

-- Three-finger swipe down toggles DMS's workspace overview -- the same thing
-- SUPER+TAB does (dms/binds.lua), so this is a gesture onto an existing
-- action rather than a second implementation. Hyprland has no built-in
-- overview; the overview belongs to DMS, hence the IPC call.
hl.gesture({
    fingers   = 3,
    direction = "down",
    action    = function()
        hl.exec_cmd("dms ipc call hypr toggleOverview")
    end,
})

-- ==================
-- GENERAL LAYOUT
-- ==================
hl.config({
    general = {
        gaps_in     = 5,
        gaps_out    = 5,
        border_size = 2,
        layout      = "dwindle",
    },
})

-- ==================
-- WORKSPACES
-- ==================
-- Eight fixed workspaces that exist from login whether or not they hold a
-- window, so the relative binds in dms/binds.lua ("e+1" / "e-1") walk 1..8 and
-- never invent a ninth. Without `persistent`, an empty workspace vanishes and
-- the stepping binds have nowhere to go.
for i = 1, 8 do
    hl.workspace_rule({ workspace = tostring(i), persistent = true })
end

-- ==================
-- DECORATION
-- ==================
hl.config({
    decoration = {
        rounding         = 12,
        active_opacity   = 1.0,
        inactive_opacity = 1.0,
        shadow = {
            enabled      = true,
            range        = 30,
            render_power = 4,
            offset       = "0 5",
            color        = "rgba(00000070)",
        },
    },
})

-- ==================
-- ANIMATIONS
-- ==================
hl.config({
    animations = { enabled = true },
})

hl.animation({ leaf = "windowsIn",   enabled = true, speed = 3, bezier = "default" })
hl.animation({ leaf = "windowsOut",  enabled = true, speed = 3, bezier = "default" })
hl.animation({ leaf = "workspaces",  enabled = true, speed = 5, bezier = "default" })
-- Special workspaces (the quake terminal) drop down from the top instead of
-- sliding in from the side like regular workspaces. A bare "slidevert" comes
-- up from the bottom; the negative movement percentage flips it. Speed is in
-- deciseconds, so lower is faster.
hl.animation({ leaf = "specialWorkspace", enabled = true, speed = 1.5, bezier = "default", style = "slidevert -100%" })
hl.animation({ leaf = "windowsMove", enabled = true, speed = 4, bezier = "default" })
hl.animation({ leaf = "fade",        enabled = true, speed = 3, bezier = "default" })
hl.animation({ leaf = "border",      enabled = true, speed = 3, bezier = "default" })

-- ==================
-- LAYOUTS
-- ==================
hl.config({
    dwindle = { preserve_split = true },
    master  = { mfact = 0.5 },
})

-- ==================
-- MISC
-- ==================
hl.config({
    misc = {
        disable_hyprland_logo    = true,
        disable_splash_rendering = true,
        -- If the lock screen dies ("oopsie daisy"), let a new one take over
        -- instead of stranding the session. From a TTY, launch hyprlock on
        -- the session (WAYLAND_DISPLAY + HYPRLAND_INSTANCE_SIGNATURE set) and
        -- type the password, even if nothing is drawn yet. A DMS restart
        -- alone did not recover it (2026-12-05).
        allow_session_lock_restore = true,
    },
})

-- ==================
-- WINDOW RULES
-- ==================
hl.window_rule({ match = { class = "^(org\\.wezfurlong\\.wezterm)$" }, tile     = true })
hl.window_rule({ match = { class = "^(org\\.gnome\\.)" },              rounding = 12   })
hl.window_rule({ match = { class = "^(gnome-control-center)$" },       tile     = true })
hl.window_rule({ match = { class = "^(pavucontrol)$" },                tile     = true })
hl.window_rule({ match = { class = "^(nm-connection-editor)$" },       tile     = true })
hl.window_rule({ match = { class = "^(gnome-calculator)$" },           float    = true })
hl.window_rule({ match = { class = "^(galculator)$" },                 float    = true })
hl.window_rule({ match = { class = "^(blueman-manager)$" },            float    = true })
hl.window_rule({ match = { class = "^(org\\.gnome\\.Nautilus)$" },     float    = true })
hl.window_rule({ match = { class = "^(xdg-desktop-portal)$" },         float    = true })
hl.window_rule({ match = { class = "^(zoom)$" },                       float    = true })

hl.window_rule({
    match = { class = "^(steam)$", title = "^(notificationtoasts)" },
    pin   = true,
})

hl.window_rule({
    match = { class = "^(firefox)$", title = "^(Picture-in-Picture)$" },
    float = true,
})

-- Quake terminal: SUPER+grave drops it from the top. The window is started at
-- login (see autostart) with this class and lives on the "quake" special
-- workspace, which the bind below shows and hides. Floating, 60% wide and 40%
-- of the height, centred just under the bar.
hl.window_rule({
    name  = "quake-terminal",
    match = { class = "^(io\\.quake\\.terminal)$" },

    workspace = "special:quake silent",
    float     = true,
    size      = "(monitor_w*0.6) (monitor_h*0.4)",
    move      = "(monitor_w*0.2) 48",
})

-- DMS windows: Hyprland doesn't size these correctly so float is disabled
-- hl.window_rule({ match = { class = "^(org%.quickshell)$" }, float = true })

hl.layer_rule({
    match   = { namespace = "^(quickshell)$" },
    no_anim = true,
})

-- ==================
-- SPECIAL BINDS
-- ==================
-- Showing the special workspace does not focus a window that has never had
-- focus (the quake terminal is started silently at login), so focus it
-- explicitly whenever the toggle has just shown it.
hl.bind("SUPER + grave", function()
    hl.dispatch(hl.dsp.workspace.toggle_special("quake"))
    local shown = hl.get_active_special_workspace()
    if shown and shown.name == "special:quake" then
        hl.dispatch(hl.dsp.focus({ window = "class:^(io\\.quake\\.terminal)$" }))
    end
end)
hl.bind("SUPER + backslash", hl.dsp.exec_cmd("1password --quick-access"))

-- Tab switching on ALT+SHIFT+[ / ]. Firefox's own shortcuts are not
-- user-configurable without an extension, so instead of rebinding Firefox we
-- translate the combo into the Ctrl+PageUp/PageDown it already understands,
-- via sendshortcut into the focused window.
--
-- Deliberately global rather than Firefox-only: Hyprland has no per-app binds,
-- and Ctrl+PageUp/Down is "previous/next tab" in most tabbed apps anyway. In a
-- terminal it may scroll instead -- harmless, but that is the trade.
-- Prior = PageUp, Next = PageDown.
hl.bind("ALT + SHIFT + bracketleft",
    hl.dsp.send_shortcut({ mods = "CTRL", key = "Prior", window = "activewindow" }))
hl.bind("ALT + SHIFT + bracketright",
    hl.dsp.send_shortcut({ mods = "CTRL", key = "Next", window = "activewindow" }))

-- ==================
-- SOURCED CONFIGS
-- ==================
-- Everything DMS generates is gitignored, so a fresh checkout has none of it
-- until DMS has run once — hence pcall rather than require. A hard require
-- here would abort the whole config and leave a new machine with no desktop
-- at all. DMS writes these as native Lua since 1.6.3 and reloads Hyprland
-- itself, so they appear moments into the first session.
pcall(require, "dms.outputs")
pcall(require, "dms.layout")
pcall(require, "dms.colors")
pcall(require, "dms.cursor")
pcall(require, "dms.windowrules")

-- Hand-written, always present: keep this one a hard require so a genuine
-- mistake in it is loud rather than silently dropping every keybind.
require("dms.binds")
