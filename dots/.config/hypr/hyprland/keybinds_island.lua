-- The island's page chords. Separate file: keybinds.lua is at its file-length
-- allow-list row and may not grow. Required after keybinds.lua, so hl.bind here is
-- already the wrapper that arms the Super-release interrupt.

hl.bind("SUPER + O", hl.dsp.global("quickshell:islandAsk"), { description = "Shell: Island - ask" })
