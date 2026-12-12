// The tour's content. Layout lives in Tour.qml and never needs touching to add,
// cut, reorder or translate a step.
//
// Written for someone who has never used Linux: a thing is explained before it
// is named, and never named in jargon. No "tiling", no "compositor", no "window
// manager". `keys` are rendered as keycaps and must match what `hyprctl binds`
// reports, not what reads nicely. `demo` is a GlobalStates flag opened while the
// step is on screen and closed on the way out, so the user sees the real surface
// rather than a picture of one.

const steps = [
    {
        icon: "waving_hand",
        title: "Welcome to KOOMPI",
        body: "This is your desktop. In the next few minutes you will see every part of it.\n\nYou can leave at any time and pick up where you left off.",
        keys: [],
        demo: ""
    },
    {
        icon: "toolbar",
        title: "The strip along the top",
        body: "It is always there. On the left is the KOOMPI logo and the name of the program you are using. In the middle are your desks. On the right are the network, the battery and the clock.",
        keys: [],
        demo: ""
    },
    {
        icon: "grid_view",
        title: "Desks, not one crowded screen",
        body: "Instead of piling every window on one screen, you get several separate desks. Put your writing on one and your browser on another, and switch between them.\n\nScroll on the desks in the middle of the strip, or use these keys.",
        keys: ["Super", "Page Down"],
        demo: ""
    },
    {
        icon: "apps",
        title: "Tap Super to find anything",
        body: "Tap Super on its own, or click the KOOMPI logo at the left end of the strip, and your programs come out in a column at the top left, the ones you use most first.\n\nStart typing and the column finds anything: programs, open windows, settings, files, sums, the web. This is the fastest way to open anything, and it is the one thing worth remembering from this tour.",
        keys: ["Super"],
        demo: "launchpadOpen"
    },
    {
        icon: "select_window",
        title: "See every window at once",
        body: "When you lose a window, this shows your desks side by side, each one tiled the way you left it. Click a desk or a window to go there, drag a window onto another desk to move it, or just type its name.",
        keys: ["Super", "Tab"],
        demo: "overviewOpen"
    },
    {
        icon: "notifications",
        title: "What is waiting for you",
        body: "The switches for Wi-Fi, Bluetooth, sound, brightness and the rest, with your notifications under them, grouped by app with a clear button on each group. Messages from the computer itself sit in a System group. Click Wi-Fi, Bluetooth or Sound to pick a network or device.",
        keys: ["Super", "N"],
        demo: "sidebarRightOpen"
    },
    {
        icon: "auto_awesome",
        title: "The assistant",
        body: "Press Super and A and the assistant opens over your desktop. Ask it anything about this computer. Escape puts it away.\n\nFor a quick question, press Super and O: a one-line field opens under the bar. Tab there goes to the translator.",
        keys: ["Super", "A"],
        demo: ""
    },
    {
        icon: "keyboard_arrow_right",
        title: "Moving between windows",
        body: "Hold Super and press an arrow to jump to the window next to the one you are in. Add Shift and the arrow pushes the window itself that way.\n\nThe mouse still works: hold Super and drag a window to move it, or drag with the right button to change its size.\n\nTo keep several windows in one place as tabs, press Super, Alt and G.",
        keys: ["Super", "←→↑↓"],
        demo: ""
    },
    {
        icon: "move_item",
        title: "Sending a window to another desk",
        body: "Hold Super and Alt and press a desk's number. The window goes there and you stay where you are.",
        keys: ["Super", "Alt", "1–0"],
        demo: ""
    },
    {
        icon: "swap_horiz",
        title: "Back to the window you were just in",
        body: "Tap Alt and Tab to jump back to the last window you used, on any desk. Tap it again to come back.\n\nWith Shift added, it steps through the windows on this desk.",
        keys: ["Alt", "Tab"],
        demo: ""
    },
    {
        icon: "menu_open",
        title: "What a window can do",
        body: "Click Window in the top strip, after the program's name. Make it fill the screen, let it float free, pin it in front, send it to another desk, or close it. Click the name itself to quit the program.",
        keys: [],
        demo: ""
    },
    {
        icon: "menu",
        title: "A program's own menus",
        body: "When a program has its own menus - File, Edit, View - they sit in the top strip, right after its name, instead of inside its window. Click one to open it.",
        keys: [],
        demo: ""
    },
    {
        icon: "gesture",
        title: "Touchpad shortcuts",
        body: "Four fingers left or right moves between desks. Four fingers up shows every window. Four fingers spread apart opens the list of programs. Three fingers move the window you are in.",
        keys: [],
        demo: ""
    },
    {
        icon: "wallpaper",
        title: "Making it yours",
        body: "Pick a wallpaper. The colours around it stay the same, so everything stays easy to read. In Settings, each desk can have a wallpaper of its own.",
        keys: ["Ctrl", "Super", "T"],
        demo: "wallpaperSelectorOpen"
    },
    {
        icon: "keyboard",
        title: "Every shortcut, in one place",
        body: "You are not expected to remember any of this. This list is always one key away, and it stays correct because it is built from the shortcuts themselves.",
        keys: ["Super", "/"],
        demo: "cheatsheetOpen"
    },
    {
        icon: "logout",
        title: "Finishing up",
        body: "Lock the screen when you step away. To log out, restart or shut down, use the power button at the top of the panel from a few steps ago, or these keys.",
        keys: ["Ctrl", "Alt", "Delete"],
        demo: ""
    }
];
