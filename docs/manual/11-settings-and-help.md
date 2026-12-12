# Settings, and getting help

## Settings

`Super+I` opens KOOMPI Settings.
`Super+I` again closes it.

The pages are Quick, General, Bar, Background, Interface, Displays, Input, Shortcuts, Network, Bluetooth, Sound, Power, Privacy, Account, AI, Services and About.

Settings opens with a ring on the page you are on in the list.
`Up` and `Down` show the page above or below; `Enter` goes into the page.
`Tab` then moves through the page from top to bottom and comes back round to the list; Shift with `Tab` goes the other way.
`Enter` or `Space` presses whatever has the ring.
A row of choices, such as the bar's position, is one stop: the arrow keys move along it and choose as they go.
`Enter` in a box you type in keeps what you typed; only the system prompt, under AI, takes more than one line.
`Escape` in such a box goes back to the list, and `Escape` again closes Settings.
Page Down and Page Up scroll the page; with Ctrl they turn to the next or the previous page, from anywhere.

Go straight to one from a terminal:

```sh
koompi settings bluetooth
koompi settings power
```

## Bigger or smaller on one screen

Settings, then Displays, then Scale under the screen you want to change.
125% makes text and windows a quarter bigger; the size shown with each choice is how much room that leaves, as if the screen had that many pixels.
Recommended is what the screen's own size suggests.

The change happens at once and asks whether to keep it.
Keep saves it; Revert, or 15 seconds without an answer, puts it back.
A screen beside it moves along so the two still meet.

The scale belongs to that screen, not to the socket it is plugged into.
Two monitors that take turns on the same HDMI socket each keep their own.

## A projector or a second screen

Settings, then Displays.
With two screens on, the page starts with Extend or Mirror.
Extend gives you one desktop across both; Mirror shows the same picture on both, a laptop's own screen when there is one, which is what you want for a talk.

Each screen also has Resolution, where "Best for this display" is the one to keep unless a projector asks for less, and, on a screen you plugged in, Rotation for a monitor turned on its side.

Every change asks whether to keep it, the same as Scale: Keep saves it, Revert or 15 seconds puts it back.

## Less movement

Settings, then Quick, then Reduce motion.
With it on, panels, menus and buttons stop sliding and simply fade in a blink, and windows and desks appear without any animation.
The icon and name of a program that is starting stop pulsing and stay a little dim until its window arrives.
It is off by default.

## The list of every shortcut

`Super+/`.

It is built from the shortcuts themselves rather than written by hand, so it cannot drift out of date the way this manual can.
When the two disagree, believe `Super+/`.

## The tour

`Super+Shift+/` walks you through the desktop and opens each part as it names it.
It takes a few minutes and you can leave whenever you like.

If you have just installed KOOMPI Desktop, start there and come back here afterwards.

## Your own shortcuts

Your keybinds live in a file of your own that an update never overwrites:

```
~/.config/hypr/custom/keybinds.lua
```

`Ctrl+Super+Alt+/` opens it.

## When the desktop misbehaves

```sh
koompi doctor
```

reports what is running, what is installed and what is missing, and changes nothing.

If the top strip vanishes because the shell crashed, it comes back by itself within a few seconds.
If it keeps crashing, a red note says so, and `Ctrl+Super+R` tries again.
`Ctrl+Super+R` restarts the shell without touching your windows.
`koompi reload` reloads the whole configuration and restarts the shell.

## Language

`Super+Space` switches the keyboard between English and Khmer.
Which one is live is shown in the top strip.

`Super+K` puts a keyboard on the screen, for a tablet or a laptop with a broken key.

## Ending the day

| Keys | Does |
| --- | --- |
| `Super+L` | lock the screen |
| `Super+Shift+L` | sleep |
| `Ctrl+Alt+Delete` | the session menu: lock, sleep, log out, restart, shut down, task manager, firmware setup; restart and shut down wait ten seconds, Escape cancels |
| `Ctrl+Shift+Alt+Super+Delete` | shut down, no menu, no question |

Closing the lid locks the screen unless an external monitor is attached.
