.pragma library

// vim's h j k l as the arrows on the island, by the key or by its place on the keyboard (X keycodes 43 to 46), so
// a Khmer layout keeps them. With a modifier held they are themselves.
const places = { 43: "h", 44: "j", 45: "k", 46: "l" };

// The key's place, only when what it typed is no Latin key: a Khmer letter. A virtual keyboard (wtype, an on-screen
// one) numbers its keys its own way, so a place is believed only where the key itself says nothing. -1 otherwise.
function place(event) {
    return event.key > 0x7f && event.key < 0x01000000 ? event.nativeScanCode : -1;
}

function letter(event) {
    if (event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier | Qt.ShiftModifier))
        return "";
    const typed = { [Qt.Key_H]: "h", [Qt.Key_J]: "j", [Qt.Key_K]: "k", [Qt.Key_L]: "l" }[event.key];
    return typed ?? places[place(event)] ?? "";
}

// the arrow key the event stands for: an arrow as itself, h j k l as Left Down Up Right
function arrow(event) {
    return { "h": Qt.Key_Left, "j": Qt.Key_Down, "k": Qt.Key_Up, "l": Qt.Key_Right }[letter(event)] ?? event.key;
}
