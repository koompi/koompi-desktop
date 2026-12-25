# Files

## Browsing

`Super+E` opens Files.
On a machine without it, the key opens Dolphin, or whichever file manager is there.

| Press | To |
|---|---|
| `Enter` | open |
| `Space` | look at it without opening |
| type a few letters | show only the names that match |
| `Ctrl+F` | search inside this folder |
| `Ctrl+T` | open another tab |
| `Ctrl+\` | put two folders side by side |
| `F6` | move to the list on the left |
| `F12` | show the terminal, in the same folder |

Dates, sizes and a preview of the selected file are on the right; `Alt+P` puts them away.
Files takes the light or dark colours of the strip along the top.
To see more or less of the wallpaper through it, press `Ctrl+=` or `Ctrl+-`; `Ctrl+0` goes back.

Dolphin stays in your apps.
To use it for everything again:

```sh
sudo pacman -Rns koompi-lunar
xdg-mime default org.kde.dolphin.desktop inode/directory
```

## USB sticks and memory cards

Plug one in and it appears under **Devices** on the left.
Click it to open it.
If it is locked with a password, Files asks for the password first.

Press the eject button beside its name before you pull it out.
Files says when it is safe to remove, or which stick is still in use.

## Finding

Tap Super, type `~`, then part of the name.
The column looks through your files and shows nothing else.
Enter opens the one you picked in whatever program owns that kind of file.

## Looking without opening

Quick Look shows you what is in a file without launching anything.

```sh
koompi preview ~/Documents/contract.pdf
```

It knows images, video, audio, PDFs and anything that is really text.
The same command again closes it, and so do Space and Escape inside the preview.

In Files, select a file and press Space.

For the same in Dolphin, run this once:

```sh
koompi preview install
```

That is the same gesture macOS gives you.

## Sending a file to Google Drive

```sh
koompi preview drive ~/Documents/report.pdf
```

With `rclone` set up against a Drive remote, the file is uploaded for you.
Without one, the file goes onto your clipboard so you can paste it in yourself.
Either way, Drive opens in your browser.
In Files, right-click a file and choose **Send To**, then **Google Drive**.

## Sending a file to a phone

Tap Super and type `phone`: **Share files with a phone** opens LocalSend, which swaps files with any phone or computer running LocalSend on the same network, with no pairing.
In Files, right-click what you want to send and choose **Send To**, then **Phone or Computer Nearby**.

## Signing a document

You need your signature once, as an image with nothing behind it.

```sh
koompi signature capture           # hold the paper up to the camera
koompi signature from ~/Pictures/sig.jpg   # or use a photo you already took
koompi signature list
```

`Super+Shift+E` runs the camera capture directly.

To put it on the toolbar of the PDF reader:

```sh
koompi signature install-okular
```
