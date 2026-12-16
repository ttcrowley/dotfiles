-- This is an example Hyprland Lua config file.
-- Refer to the wiki for more information.
-- https://wiki.hypr.land/Configuring/Start/

-- Please note not all available settings / options are set here.
-- For a full list, see the wiki

-- You can (and should!!) split this configuration into multiple files
-- Create your files separately and then require them like this:
-- require("myColors")


-- Home directory, so nothing below has to hard-code /home/<user>
local home = (os and os.getenv and os.getenv("HOME")) or "/home/crowley"

------------------
---- MONITORS ----
------------------

-- See https://wiki.hypr.land/Configuring/Basics/Monitors/
hl.monitor({
    output   = "DP-1",
    mode     = "1920x1080@164.97",
    position = "auto",
    scale    = "1",
})

---------------------
---- MY PROGRAMS ----
---------------------

-- Set programs that you use
local terminal    = "kitty"
local browser     = "zen-browser"
local notes       = "obsidian"
local games       = "steam"
local fileManager = "kitty -e zsh -ic yazi"

-------------------
---- AUTOSTART ----
-------------------

-- See https://wiki.hypr.land/Configuring/Basics/Autostart/

-- Autostart necessary processes (like notifications daemons, status bars, etc.)
-- Or execute your favorite apps at launch like this:
--
hl.on("hyprland.start", function()
   hl.exec_cmd("hyprpaper")
   hl.exec_cmd("hypridle")

   -- Clipboard
   hl.exec_cmd("wl-paste --type text --watch cliphist store")
   hl.exec_cmd("wl-paste --type image --watch cliphist store")

   -- Quickshell
   hl.exec_cmd("qs")
   hl.exec_cmd("qs -p ~/.config/quickshell/dock -d")

   -- EasyEffects
   hl.exec_cmd("easyeffects --gapplication-service")

   -- Study Companion
   hl.exec_cmd("/home/crowley/.local/bin/study-app --background")

   -- Steam
   hl.exec_cmd("steam -silent")
end)

-------------------------------
---- ENVIRONMENT VARIABLES ----
-------------------------------

-- See https://wiki.hypr.land/Configuring/Advanced-and-Cool/Environment-variables/

hl.env("XCURSOR_SIZE", "24")
hl.env("HYPRCURSOR_SIZE", "24")
hl.env("XCURSOR_THEME", "Bibata-Modern-Ice")

hl.env("XDG_CURRENT_DESKTOP","Hyprland")
hl.env("XDG_SESSION_TYPE", "wayland")
hl.env("XDG_SESSION_DESKTOP", "Hyprland")

--hl.env("GDK_BACKEND", " wayland,x11,*")
hl.env("QT_QPA_PLATFORM", "wayland;xcb")
hl.env("QT_QPA_PLATFORMTHEME", "qt6ct")
hl.env("QT_AUTO_SCREEN_SCALE_FACTOR", "1")
hl.env("QT_WAYLAND_DISABLE_WINDOWDECORATION", "1")
hl.env("XDG_MENU_PREFIX", "arch-")

-- hyrshot local downloads
hl.env("HYPRSHOT_DIR", home .. "/Imagens/Screenshots")


-----------------------
----- PERMISSIONS -----
-----------------------

-- See https://wiki.hypr.land/Configuring/Advanced-and-Cool/Permissions/
-- Please note permission changes here require a Hyprland restart and are not applied on-the-fly
-- for security reasons

-- hl.config({
--   ecosystem = {
--     enforce_permissions = true,
--   },
-- })

-- hl.permission("/usr/(bin|local/bin)/grim", "screencopy", "allow")
-- hl.permission("/usr/(lib|libexec|lib64)/xdg-desktop-portal-hyprland", "screencopy", "allow")
-- hl.permission("/usr/(bin|local/bin)/hyprpm", "plugin", "allow")


-----------------------
---- LOOK AND FEEL ----
-----------------------

-- Refer to https://wiki.hypr.land/Configuring/Basics/Variables/
hl.config({
    general = {
        gaps_in  = 4,
        gaps_out = 0,

        border_size = 3,

        col = {
           --  active_border   = { colors = {"#A4A4A4"}},
           --  inactive_border = "rgba(44, 44, 44, 1)"
	   pcall(require, "theme-colors")
        },

        -- Set to true to enable resizing windows by clicking and dragging on borders and gaps
        resize_on_border = false,

        -- Please see https://wiki.hypr.land/Configuring/Advanced-and-Cool/Tearing/ before you turn this on
        allow_tearing = false,

        layout = "scrolling",
    },

    decoration = {
        rounding       = 1,
        rounding_power = 2,

        -- Change transparency of focused and unfocused windows
        active_opacity   = 1.0,
        inactive_opacity = 1.0,

        shadow = {
            enabled      = true,
            range        = 4,
            render_power = 3,
            color        = 0xee1a1a1a,
        },

        blur = {
            enabled   = true,
	    variant = "haze",
            size      = 6,
            passes    = 3,
            vibrancy  = 0.25,
	    noise     = 0.085,
	    contrast  = 0.95,
            
	    brightness = 0.85,
            vibrancy_darkness = 0.3,

	    new_optimizations = true,
	    ignore_opacity = true,
	    xray = false,

	    popups = true,
            special = false,
            input_methods = false,

	    variant = "acrylic",

	    acrylic = {
              aberration = 0.25,
	      clarity = 0,
	      refraction = 25,
	      tint = 0x14F6917E,
	    },
        },
    },

    animations = {
        enabled = true,
    },
})


-- Default curves and animations, see https://wiki.hypr.land/Configuring/Advanced-and-Cool/Animations/
hl.curve("easeOutQuint",   { type = "bezier", points = { {0.23, 1},    {0.32, 1}    } })
hl.curve("easeInOutCubic", { type = "bezier", points = { {0.65, 0.05}, {0.36, 1}    } })
hl.curve("linear",         { type = "bezier", points = { {0, 0},       {1, 1}       } })
hl.curve("almostLinear",   { type = "bezier", points = { {0.5, 0.5},   {0.75, 1}    } })
hl.curve("quick",          { type = "bezier", points = { {0.15, 0},    {0.1, 1}     } })

-- Default springs
hl.curve("easy",           { type = "spring", mass = 1, stiffness = 71.2633, dampening = 15.8273644 })

hl.animation({ leaf = "global",        enabled = true,  speed = 10,   bezier = "default" })
hl.animation({ leaf = "border",        enabled = true,  speed = 5.39, bezier = "easeOutQuint" })
hl.animation({ leaf = "windows",       enabled = true,  speed = 4.79, spring = "easy" })
hl.animation({ leaf = "windowsIn",     enabled = true,  speed = 4.1,  spring = "easy",         style = "popin 87%" })
hl.animation({ leaf = "windowsOut",    enabled = true,  speed = 1.49, bezier = "linear",       style = "popin 87%" })
hl.animation({ leaf = "fadeIn",        enabled = true,  speed = 1.73, bezier = "almostLinear" })
hl.animation({ leaf = "fadeOut",       enabled = true,  speed = 1.46, bezier = "almostLinear" })
hl.animation({ leaf = "fade",          enabled = true,  speed = 3.03, bezier = "quick" })
hl.animation({ leaf = "layers",        enabled = true,  speed = 3.81, bezier = "easeOutQuint" })
hl.animation({ leaf = "layersIn",      enabled = true,  speed = 4,    bezier = "easeOutQuint", style = "fade" })
hl.animation({ leaf = "layersOut",     enabled = true,  speed = 1.5,  bezier = "linear",       style = "fade" })
hl.animation({ leaf = "fadeLayersIn",  enabled = true,  speed = 1.79, bezier = "almostLinear" })
hl.animation({ leaf = "fadeLayersOut", enabled = true,  speed = 1.39, bezier = "almostLinear" })
hl.animation({ leaf = "workspaces",    enabled = true,  speed = 1.94, bezier = "almostLinear", style = "fade" })
hl.animation({ leaf = "workspacesIn",  enabled = true,  speed = 1.21, bezier = "almostLinear", style = "fade" })
hl.animation({ leaf = "workspacesOut", enabled = true,  speed = 1.94, bezier = "almostLinear", style = "fade" })
hl.animation({ leaf = "zoomFactor",    enabled = true,  speed = 7,    bezier = "quick" })

-- Ref https://wiki.hypr.land/Configuring/Basics/Workspace-Rules/
-- "Smart gaps" / "No gaps when only"
-- uncomment all if you wish to use that.
-- hl.workspace_rule({ workspace = "w[tv1]", gaps_out = 0, gaps_in = 0 })
-- hl.workspace_rule({ workspace = "f[1]",   gaps_out = 0, gaps_in = 0 })
-- hl.window_rule({
--     name  = "no-gaps-wtv1",
--     match = { float = false, workspace = "w[tv1]" },
--     border_size = 0,
--     rounding    = 0,
-- })
-- hl.window_rule({
--     name  = "no-gaps-f1",
--     match = { float = false, workspace = "f[1]" },
--     border_size = 0,
--     rounding    = 0,
-- })

-- See https://wiki.hypr.land/Configuring/Layouts/Dwindle-Layout/ for more
hl.config({
    dwindle = {
        preserve_split = true, -- You probably want this
    },
})

-- See https://wiki.hypr.land/Configuring/Layouts/Master-Layout/ for more
hl.config({
    master = {
        new_status = "master",
    },
})

--Scrolling layout
hl.config({ scrolling = {
 column_width = 0.5,	
 explicit_column_widths = "0.5",
 fullscreen_on_one_column = true,	
 follow_focus = 1,
 focus_fit_method = 1,
 follow_min_visible = 0.4,

 wrap_focus = true,
 wrap_swapcol = true,
 direction = "right",

} })

----------------
----  MISC  ----
----------------

hl.config({
    misc = {
        force_default_wallpaper = 0,    -- Set to 0 or 1 to disable the anime mascot wallpapers
        disable_hyprland_logo   = true, -- If true disables the random hyprland logo / anime girl background. :(
    },
})


---------------
---- INPUT ----
---------------

hl.config({
    input = {
	kb_layout  = "br",
        kb_variant = "",
        kb_model   = "",
        kb_options = "",
        kb_rules   = "",

        follow_mouse = 0,

        sensitivity = 0, -- -1.0 - 1.0, 0 means no modification.

        touchpad = {
            natural_scroll = false,
        },
    },
})

hl.gesture({
    fingers = 3,
    direction = "horizontal",
    action = "workspace"
})

-- Example per-device config
-- See https://wiki.hypr.land/Configuring/Advanced-and-Cool/Devices/ for more
hl.device({
    name        = "epic-mouse-v1",
    sensitivity = -0.5,
})


---------------------
---- KEYBINDINGS ----
---------------------

local mainMod = "SUPER" -- Sets "Windows" key as main modifier

-- Example binds, see https://wiki.hypr.land/Configuring/Basics/Binds/ for more
hl.bind(mainMod .. " + RETURN", hl.dsp.exec_cmd(terminal))
local closeWindowBind = hl.bind(mainMod .. " + Delete", hl.dsp.window.close())
-- closeWindowBind:set_enabled(false)
hl.bind(mainMod .. " + M", hl.dsp.exec_cmd("command -v hyprshutdown >/dev/null 2>&1 && hyprshutdown || hyprctl dispatch 'hl.dsp.exit()'"))

--FileManager
hl.bind(mainMod .. " + E", hl.dsp.exec_cmd(fileManager))

--floatwindow
hl.bind(mainMod .. " + W", hl.dsp.window.float({ action = "toggle" }))
--hl.bind(mainMod .. " + P", hl.dsp.window.pseudo())
hl.bind(mainMod .. " + Alt_L", hl.dsp.layout("togglesplit"))    -- dwindle only

--meus programas
hl.bind(mainMod .. " + B", hl.dsp.exec_cmd(browser))
hl.bind(mainMod .. " + O", hl.dsp.exec_cmd(notes))
hl.bind(mainMod .. " + G", hl.dsp.exec_cmd(games))

-- hyprshot
--hl.bind(" + PRINT", hl.dsp.exec_cmd("hyprshot -m output"))
hl.bind(" + PRINT", hl.dsp.exec_cmd("qs -p ~/.config/quickshell/dock ipc call dock shot"))

-- maximixar - fullscreen
hl.bind(mainMod .. "+ SPACE", hl.dsp.window.fullscreen({mode = "maximized", action = "toggle"}))
hl.bind(mainMod .. "+ SHIFT + SPACE", hl.dsp.window.fullscreen({mode = "fullscreen", action = "toggle"}))

--cliphist
hl.bind(mainMod .. " + V", hl.dsp.exec_cmd("qs -p ~/.config/quickshell/dock ipc call clipboard toggle"))

--dock
hl.bind(mainMod .. "+ d", hl.dsp.exec_cmd("qs -p ~/.config/quickshell/dock ipc call dock toggle"))

hl.bind(mainMod .. " + u", hl.dsp.exec_cmd("qs -p ~/.config/quickshell/dock ipc call dock utils"))


-- open / focus the window
hl.bind(mainMod .. "+ f", hl.dsp.exec_cmd("~/.local/bin/study-open"))
-- Pomodoro from anywhere, without opening the window
-- (if your other SHIFT binds are written differently, copy that form)
hl.bind(mainMod .. "+ SHIFT + f", hl.dsp.exec_cmd("~/.local/bin/study pomo toggle"))
hl.bind(mainMod .. "+ CTRL + f", hl.dsp.exec_cmd("~/.local/bin/study pomo skip"))


-- bar call hide
hl.bind(mainMod .. " + SHIFT + p", hl.dsp.exec_cmd("qs ipc call bar togglePin"))

--app launcher call
hl.bind(mainMod .. "+ q", hl.dsp.exec_cmd("qs -p ~/.config/quickshell/dock ipc call dock launcher"))

-- volume binds (real output, bypassing the EasyEffects virtual sink)
local sink = "alsa_output.pci-0000_00_1f.3.analog-stereo"
hl.bind(mainMod .. " + F12", hl.dsp.exec_cmd("pactl set-sink-volume " .. sink .. " +5%"), { repeating = true })
hl.bind(mainMod .. " + F11", hl.dsp.exec_cmd("pactl set-sink-volume " .. sink .. " -5%"), { repeating = true })
hl.bind(mainMod .. " + F10", hl.dsp.exec_cmd("pactl set-sink-mute " .. sink .. " toggle"))

-- HorizontalxVertical Bar
hl.bind(mainMod .. " + SHIFT + h", hl.dsp.exec_cmd("qs ipc call bar toggle"))
hl.bind(mainMod .. " + Tab", hl.dsp.exec_cmd("qs ipc call overview toggle"))

-- Power Menu call
hl.bind(mainMod .. "+ p", hl.dsp.exec_cmd("qs ipc call powermenu toggle"))


-- scrolling Layout Binds
hl.bind(mainMod .. "+ left", hl.dsp.layout("focus l"))
hl.bind(mainMod .. "+ right", hl.dsp.layout("focus r"))
hl.bind(mainMod .. " + c", hl.dsp.layout("consume"))
hl.bind(mainMod .. " + p", hl.dsp.layout("promote"))
hl.bind(mainMod .. " + comma", hl.dsp.layout("swapcol l"))

--swap
hl.bind(mainMod .."+ SHIFT + left", hl.dsp.window.swap({direction = "left"})) 
hl.bind(mainMod .."+ SHIFT + right", hl.dsp.window.swap({direction = "right"})) 
hl.bind(mainMod .."+ SHIFT + up", hl.dsp.window.swap({direction = "up"})) 
hl.bind(mainMod .."+ SHIFT + down", hl.dsp.window.swap({direction = "down"})) 

-- RESIZE WINDOW
hl.bind(mainMod .."+ CTRL + left", hl.dsp.window.resize({x= -15, y =0, relative = true}), {repeating=true})
hl.bind(mainMod .."+ CTRL + right", hl.dsp.window.resize({x=15, y =0, relative = true}),{repeating=true})
hl.bind(mainMod .."+ CTRL + up", hl.dsp.window.resize({x=0, y =-15, relative = true}), {repeating=true})
hl.bind(mainMod .."+ CTRL + down", hl.dsp.window.resize({x=0, y =15, relative = true}), {repeating=true})

-- Move focus with mainMod + arrow keys
-- hl.bind(mainMod .. " + left",  hl.dsp.focus({ direction = "left" }))
-- hl.bind(mainMod .. " + right", hl.dsp.focus({ direction = "right" }))
-- hl.bind(mainMod .. " + up",    hl.dsp.focus({ direction = "up" }))
-- hl.bind(mainMod .. " + down",  hl.dsp.focus({ direction = "down" }))

-- Switch workspaces with mainMod + [0-9]
-- Move active window to a workspace with mainMod + SHIFT + [0-9]
for i = 1, 10 do
    local key = i % 10 -- 10 maps to key 0
    hl.bind(mainMod .. " + " .. key,             hl.dsp.focus({ workspace = i}))
    hl.bind(mainMod .. " + SHIFT + " .. key,     hl.dsp.window.move({ workspace = i }))
end

-- Example special workspace (scratchpad)
hl.bind(mainMod .. " + S",         hl.dsp.workspace.toggle_special("rascunho"))
hl.bind(mainMod .. " + SHIFT + S", hl.dsp.window.move({ workspace = "special:rascunho"}))

-- Scroll through existing workspaces with mainMod + scroll
hl.bind(mainMod .. " + mouse_down", hl.dsp.focus({ workspace = "+1" }))
hl.bind(mainMod .. " + mouse_up",   hl.dsp.focus({ workspace = "-1" }))

-- Move/resize windows with mainMod + LMB/RMB and dragging
hl.bind(mainMod .. " + mouse:272", hl.dsp.window.drag(),   { mouse = true })
hl.bind(mainMod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })

-- Laptop multimedia keys for volume and LCD brightness
hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd("wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+"), { locked = true, repeating = true })
hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"),      { locked = true, repeating = true })
hl.bind("XF86AudioMute",        hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"),     { locked = true, repeating = true })
hl.bind("XF86AudioMicMute",     hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"),   { locked = true, repeating = true })
hl.bind("XF86MonBrightnessUp",  hl.dsp.exec_cmd("brightnessctl -e4 -n2 set 5%+"),                  { locked = true, repeating = true })
hl.bind("XF86MonBrightnessDown",hl.dsp.exec_cmd("brightnessctl -e4 -n2 set 5%-"),                  { locked = true, repeating = true })

-- Requires playerctl
hl.bind("XF86AudioNext",  hl.dsp.exec_cmd("playerctl next"),       { locked = true })
hl.bind("XF86AudioPause", hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioPlay",  hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioPrev",  hl.dsp.exec_cmd("playerctl previous"),   { locked = true })


--------------------------------
---- WINDOWS AND WORKSPACES ----
--------------------------------

-- See https://wiki.hypr.land/Configuring/Basics/Window-Rules/
-- and https://wiki.hypr.land/Configuring/Basics/Workspace-Rules/

-- Example window rules that are useful

local suppressMaximizeRule = hl.window_rule({
    -- Ignore maximize requests from all apps. You'll probably like this.
    name  = "suppress-maximize-events",
    match = { class = ".*" },

    suppress_event = "maximize",
})
-- suppressMaximizeRule:set_enabled(false)

hl.window_rule({
    -- Fix some dragging issues with XWayland
    name  = "fix-xwayland-drags",
    match = {
        class      = "^$",
        title      = "^$",
        xwayland   = true,
        float      = true,
        fullscreen = false,
        pin        = false,
    },

    no_focus = true,
})

-- nordend file manager
hl.window_rule({
	name = "nordened",
	match = {class = "nordend"},
	opacity = 0.80,
})

--nvim
hl.window_rule({
  name = "kitty",
  match = { class = "kitty" },
  opacity = 0.80,
})

--study
hl.window_rule({
  name = "study-app",
  match = { class = "study-app" },
  opacity = 0.80,
})

--obsidian
hl.window_rule({
	name = "obsidian2",
	match = { class = "md.obsidian.Obsidian" },
	workspace = "2 silent",
})

hl.window_rule ({
	name = "obsidian_t",
	match = {class = "^(md.obsidian.Obsidian)$"},
	opacity = 0.80,
	ignore
})


-- games
hl.window_rule({
	name = "deadlock2",
	match = { class = "steam_app_1422450" },
	workspace = "2 silent",
})

hl.window_rule({
 name = "cs2",
 match = {class = "^(cs2)$"},
 workspace = "3 silent"
})



-- Don't let hypridle blank the screen or suspend while a game / video is fullscreen.
-- The per-game rules above only place windows; this one covers every Steam game at once.
hl.window_rule({
    name  = "idle-inhibit-fullscreen-games",
    match = { class = "^steam_app_[0-9]+$" },
    idle_inhibit = "fullscreen",
})
hl.window_rule({
    name  = "idle-inhibit-fullscreen-media",
    match = { class = "^(mpv|cs2|zen|zen-browser|app.zen_browser.zen)$" },
    idle_inhibit = "fullscreen",
})

-- Layer rules also return a handle.
-- local overlayLayerRule = hl.layer_rule({
--     name  = "no-anim-overlay",
--     match = { namespace = "^my-overlay$" },
--     no_anim = true,
-- })
-- overlayLayerRule:set_enabled(false)

-- Hyprland-run windowrule
hl.window_rule({
    name  = "move-hyprland-run",
    match = { class = "hyprland-run" },

    move  = "20 monitor_h-120",
    float = true,
})


--sem bordas em fullscreen
hl.window_rule({
    name  = "no-border-fullscreen",
    match = { fullscreen = true },

    border_size = 0,
})


--slay the spire (temp)
hl.window_rule({
	name = "Slay the Spire",
	match = {class = "steam_app_2252283979",},
	workspace = "special:rascunho",
})


-- Crossfade do Wallpaper
-- -------------------------

-- 1. Define the fade animation for layers
hl.animation({
    leaf = "fadeLayers",
    enabled = true,
    speed = 100,
    bezier = "default",
})

-- 2. Apply the 'fade' animation to the hyprpaper layer
hl.layer_rule({
    name = "wallpaper-crossfade",
    match = { namespace = "^hyprpaper$" },
    animation = "fade",
})


-- layer rule do polkit the autentificação

hl.layer_rule({
    match = { namespace = "qs-polkit" },
    blur = true,
    ignore_alpha = 0.2,
})

--lyer rule to Overview
hl.layer_rule({
	match = {namespace = "qs-overview"},
	blur = true,
	ignore_alpha = 0,
})

-- WORKSPACES RULES HERE
-- ---------------------------

--Sepcial Workpace (scratchpad)

hl.workspace_rule({workspace = "special:rascunho", gaps_out = 100})

hl.config({
    decoration = {
        dim_special = 0.5, -- Valor entre 0.0 e 1.0 (ex: 0.5 escurece em 50%)
    }
})

