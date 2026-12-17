-- The bar by keyboard. Separate file: keybinds.lua is at its file-length
-- allow-list row and may not grow. Required after keybinds.lua, so hl.bind here is
-- already the wrapper that arms the Super-release interrupt.
-- Super+Alt+B gives the focused monitor's bar the keys; Left and Right walk its items,
-- Enter clicks, Down opens a menu, Escape or Super+Alt+B again gives the keys back
-- (modules/koompi/bar/BarKeys.qml).

hl.bind("SUPER + ALT + B", hl.dsp.global("quickshell:barFocus"), { description = "Shell: Bar - use it from the keyboard" })
