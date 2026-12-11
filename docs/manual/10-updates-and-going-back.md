# Updates, and going back

## Updating

```sh
koompi update
```

That is the whole thing.
There are two ways KOOMPI Desktop can be installed, and the command works out which one you have and does the right thing for it.

When updates are waiting, an update icon appears in the top strip.
Click it for a card that says how many packages can be updated, then press Update now and the same command runs in a terminal window.
Check again, or a middle-click on the icon, looks again.

Useful flags:

```sh
koompi update --dry-run     # say what would happen, change nothing
koompi update --yes         # ask nothing
koompi update --no-reload   # leave the running session alone until next login
koompi update --firmware    # firmware only, nothing else
koompi update --back        # go back to the last version that started cleanly
```

An update needs 2 GiB free and refuses to run twice at once.
It keeps the machine awake while it works, and it will not restart the shell out from under a locked session.

Every real run writes a transcript, kept on your machine and never uploaded:

```sh
koompi doctor --last-update
```

## Your settings survive it

Your `config.json` is written once, at first run, and never touched again.
That means a better default shipped later would never reach you, so each update merges the changed defaults into your file and backs the old one up as `config.json.bak-<timestamp>` first.

Your own choices win every time there is a disagreement.

What you wrote in the notes of the old widget overlay, now gone, is still in `~/.local/state/quickshell/user/notes.txt`.
Any text editor opens it.

## One-time fixes

Some fixes cannot reach a machine that is already set up, because they change files in your own home folder.
Those ship as small one-time fixes, and each update runs the ones you have not had yet, in the same window, before it restarts the shell.
`koompi update --dry-run` lists them.
If one fails, the update says which and ends with an error, and the fix is offered again when you next log in.

## Snapshots

On a KOOMPI OS install, the disk is btrfs and the system can be photographed before it changes.

```sh
koompi snapshot create --description "before I try this"
koompi snapshot list
koompi snapshot rollback 42
```

A packaged update takes one of these on its own, before it upgrades anything.

`rollback` does not reboot for you.
It prints the remaining steps and leaves them to you, because rolling a running system back under itself is not something to do by surprise.

On a machine that is not btrfs, or was installed from a git checkout, every one of these commands says so and exits without doing anything.
Nothing breaks; there is simply nothing to snapshot.

## Going back on a git install

A machine installed from a checkout (`./setup install`) has no snapshot, and it does not need one for the desktop itself.

After every update, the desktop is checked once it has restarted: Hyprland must report no config error it did not have before, and the shell must answer.
When the check passes, that version is remembered as the last good one.
When it fails, the desktop goes back to the last good version by itself, and one notice says the update did not start cleanly.
Your `config.json` goes back to how it was before the update.
Updates then skip the version that failed, until a newer one arrives.

The check only runs in a desktop that is unlocked, so an update from a text console or under the lock screen is not checked, and not remembered as good.
A machine has no last good version until its first checked update passes.

To go back by hand, for instance when something is wrong that the check cannot see:

```sh
koompi update --back
```

It puts back the files of the last good version, or of the one before it when the version you have is the last good one, and your settings as they were before that update.
Settings you changed since that update go back with them.
It works from a text console too, when the desktop does not start at all.
It refuses while the screen is locked, and when no version has been remembered as good yet.

Going back does not undo:

- packages the update installed or upgraded;
- the steps that needed sudo, such as system files and services;
- one-time fixes.

Every install and update also copies what it is about to change into a hidden folder in your home directory (its name ends in `dots-backup`), one subfolder per run, so your own edits are never the only copy.

To install one particular commit instead, put the checkout on it and re-apply it:

```sh
cd "$(cat ~/.local/state/koompi/repo-path)"
git log --oneline -10          # find the commit you want
git checkout <commit>
./setup update                 # a detached checkout is not pulled, only re-applied
```

To follow upstream again, `git checkout <branch>` and run `koompi update`.
The config defaults an update merged stay merged that way: copy `~/.config/koompi/config.json.bak-<timestamp>` over `config.json` to undo that.

`./setup uninstall` removes the files the installer recorded and leaves your packages alone.

## When something is wrong

```sh
koompi doctor
```

It checks the compositor, the shell, the portals and the supporting tools, and prints what is present, what is running and what is missing.
It changes nothing.
