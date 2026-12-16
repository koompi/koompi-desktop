# koompi-shelld protocol

`koompi-shelld` speaks NDJSON on stdio: one JSON object per line, UTF-8, `\n` terminated,
flushed per line, in both directions.
stdout carries state and events, stdin carries commands.

This document, not the Rust source, is what a consumer implements against.

One daemon multiplexes every service in the `shell-services` workspace but one, so the shell
holds one `Process` for them and the system bus holds one connection. The one apart is
`koompi-todo` (`shell-services/todo`): it owns the to-do list, runs its reminders from its own
user unit so they fire with the shell down, and talks to the shell through its own
`koompi-todo serve`, documented in `shell-services/todo/src/main.rs`.
Every message therefore carries a `service` alongside its `type`.

A field marked optional may be absent or `null`; treat both the same.
A reader must ignore message types, service names and object fields it does not know, so
the protocol can grow without a version bump.

`protocol` is `1`.

## Services

| service | crate | consumers |
|---|---|---|
| `hyprland` | `koompi-hyprland` | `HyprlandData.qml` |
| `network` | `koompi-network` | `Network.qml` |
| `power` | `koompi-power` | `ChargeLimit.qml`, `Battery.qml`, `PowerSaving.qml` |
| `brightness` | `koompi-brightness` | `Brightness.qml` |
| `bluetooth` | `koompi-bluetooth` | `BluetoothStatus.qml` |
| `mpris` | `koompi-mpris` | `MediaClock.qml` |
| `lyrics` | `koompi-lyrics` | `Lyrics.qml` |
| `usage` | `koompi-usage` | `AppUsage.qml` |

A consumer that asks for a service not named here gets `unknown_service`, never silence.

## State is a snapshot, not a diff

Every service publishes over `tokio::sync::watch`, where last value wins and a consumer
that fell behind sees what is true now rather than a queue of states that are already
wrong. This protocol keeps that property: a change emits the **whole** `state` for that
service. There are no partial updates and no field-level events, because the crates keep
no shadow copy to diff against and inventing one would be inventing state.

Consecutive changes inside 100 ms coalesce into one `state`, so a wifi scan landing 30
access points does not write 30 lines. Override with `KOOMPI_SHELLD_DEBOUNCE_MS`.
A change that leaves the `state` as it was last sent, such as a keyboard layout switch,
writes nothing. `subscribe` and `get_state` always write one.

## Nothing runs until it is asked for

A service is inert until `subscribe` names it: no proxy, no bus match, no poll.
This is not only thrift. Opening power-profiles-daemon's interface activates the daemon,
and a shell that never draws a wifi list should not be asking NetworkManager to scan.

`unsubscribe` tears the service back down. Subscribing to what is already subscribed
re-emits its `state` and is otherwise a no-op.

## Startup

1. `hello`, always the first line.
2. nothing at all until a `subscribe` arrives.

Per service named in a `subscribe`, in order: either a `state`, or an `unavailable`.
The `reply` to the `subscribe` comes after every one of them.

## Availability is per service and never fatal

`unavailable` reports one service that could not start or that lost its backing daemon.
The daemon stays up and every other service keeps running: no NetworkManager on a seat is
not a reason to lose the battery reading. This is `koompi_service::Error::Unavailable`,
which exists precisely because a seat with no battery and no NetworkManager is a working
seat and a consumer has to be able to draw that differently from a fault.

A service that goes unavailable while running is retried with the backoff in
`koompi_service::Backoff`, 250 ms doubling to 30 s. Recovery is announced by a `state`.
`koompi-shelld` exits only on `quit`, on stdin closing, or on a panic.

## stdout messages

### `hello`

| field | type | |
|---|---|---|
| `type` | string | `"hello"` |
| `protocol` | integer | `1` |
| `daemon` | string | `"koompi-shelld"` |
| `version` | string | daemon version |
| `services` | array of string | every service this build can offer |

### `state`

| field | type | |
|---|---|---|
| `type` | string | `"state"` |
| `service` | string | |
| `serial` | integer | per service, starts at 1, increases by 1 per snapshot |
| `state` | object | the service's state, below |

### `unavailable`

| field | type | |
|---|---|---|
| `type` | string | `"unavailable"` |
| `service` | string | |
| `reason` | string | `"no_bus"`, `"no_daemon"`, `"disconnected"`, `"refused"` |
| `message` | string | human readable. Not stable; do not match on it |

`no_daemon` is the backing service absent from the bus, `refused` is present but declining
to answer, `disconnected` is having lost one that was working. The `message` of a
`disconnected` names what ended it, such as a reply the daemon could not read.

### `reply`

One per command line, including a line that could not be parsed.

| field | type | |
|---|---|---|
| `type` | string | `"reply"` |
| `id` | integer, optional | the request's `id`, null when the request carried none or was unreadable |
| `ok` | boolean | |
| `error` | string | error code, only when `ok` is false |
| `message` | string | human readable, only when `ok` is false. Not stable; do not match on it |

`ok` on a write means the backing daemon accepted the call, not that the change has
landed. The result arrives as a `state`.

| code | |
|---|---|
| `malformed` | not JSON, not an object, no string `cmd`, or a line longer than 256 KiB |
| `unknown_command` | `cmd` is not one below. `message` is the command that was sent |
| `unknown_service` | no such `service`, or one this build does not carry |
| `not_subscribed` | the service is known but was never subscribed |
| `bad_request` | a required argument is missing, the wrong type, or out of range |
| `unavailable` | the service is subscribed and currently down |
| `unknown_access_point` | `network`: no access point at that path, usually a stale scan |
| `rejected` | the backing daemon refused the call |

## stdin commands

Each line is one object with a string `cmd`, an optional integer `id` echoed back in the
reply, and a `service` where the table says so.
A blank line is ignored and draws no reply.
Unknown extra fields are ignored.

| cmd | service | arguments | effect |
|---|---|---|---|
| `ping` | no | | replies `ok`. Touches nothing |
| `subscribe` | no | `services` array of string | starts each, emits its `state` or `unavailable`, then replies |
| `unsubscribe` | no | `services` array of string | stops each |
| `get_state` | yes | | re-emits that service's `state`, then replies. The `state` comes first |
| `quit` | no | | replies `ok`, then exits `0` |

Closing stdin is equivalent to `quit` without the reply.

### `hyprland` commands

None. Everything the shell writes to the compositor is a `dispatch`, which
`Quickshell.Hyprland` already owns; this service is the read side. Any `cmd` other than
`get_state` answers `unknown_command`.

### `network` commands

| cmd | arguments | maps to |
|---|---|---|
| `set_wireless_enabled` | `enabled` boolean | NetworkManager's `WirelessEnabled` |
| `request_scan` | | `Device.Wireless.RequestScan` on the wifi device |
| `connect` | `path` string, `passphrase` string optional | `AddAndActivateConnection`, or `ActivateConnection` on a saved profile |
| `disconnect` | | `DeactivateConnection` on the wifi connection |

`connect` takes the `path` of an access point from the last `state`, not an SSID: two
networks can broadcast the same SSID and the path says which radio was picked. A path from
a scan that has since been replaced answers `unknown_access_point`.

`passphrase` is carried on the `connect` itself, and nothing is persisted until
NetworkManager has accepted it, so a wrong passphrase never leaves a saved profile that
locks the user out of their own network.

A `connect` that needs a passphrase and was given none, or was given a wrong one, fails
with `rejected`.

**The reply is NetworkManager's verdict, not the call's.** `AddAndActivateConnection`
returns as soon as an activation has *started*, seconds before the network has accepted or
refused anything, so `connect` waits for the activation to reach activated or failed before
it answers. Expect it to take as long as joining a network takes; the `state` stream
carries `wifi.connecting` meanwhile. Answering at the start would report every attempt as
a success, so the consumer would never know to ask for the passphrase.

`connect` with no `passphrase` reuses the saved profile for that SSID when there is one,
picking the one NetworkManager last brought up. A profile only holds a passphrase after
NetworkManager has accepted it, so this is what makes a network the user has already
joined connect without asking again. With a `passphrase`, a new profile is always built,
and it is deleted again if the activation fails.

### `brightness` commands

| cmd | arguments | maps to |
|---|---|---|
| `set_brightness` | `panel` string, `value` number | logind's `Session.SetBrightness` for a backlight, `ddcutil setvcp 10` for a DDC monitor |

`panel` is the `id` from `state`, not the connector: two outputs can share a connector
name across cards, and a logind panel is named for its sysfs device rather than its
screen. An id no panel answers to is `unavailable`.

`value` is 0..1, the fraction the shell has always worked in, and is clamped rather than
refused. The raw value it lands on is the backend's business: whole-percent steps with a
floor of one raw unit for logind, the fraction scaled onto the reported max for DDC.
**No path writes 0.** A laptop with no external monitor cannot tell a dark panel from a
hang.

The anti-flashbang factor is the shell's: it holds the user's requested brightness to
return to and sends the product. `value` is therefore what lands on the panel, not what
the slider reads.

Writes are debounced per panel: 300 ms for DDC, which is slow and misbehaves under rapid
change, and nothing at all for logind. A `set_brightness` per animation frame is therefore
fine on the internal panel.

### `bluetooth` commands

| cmd | arguments | maps to |
|---|---|---|
| `set_powered` | `powered` boolean | an rfkill soft unblock when powering on, then `Adapter1.Powered` |
| `set_discovering` | `discovering` boolean | `Adapter1.StartDiscovery` / `StopDiscovery` |
| `connect` | `device` string | `Device1.Connect` |
| `disconnect` | `device` string | `Device1.Disconnect` |
| `pair` | `device` string | `Device1.Pair` |
| `forget` | `device` string | `Adapter1.RemoveDevice`, the adapter taken from the device's own path |

`device` is the BlueZ object path from the last `state`, not an address. It is named
`device` rather than `network`'s `path` because a bluetooth command can address either an
adapter or a device, and only these name the second.

`set_powered` on the default adapter, which is the first one BlueZ lists. Powering on
clears the rfkill soft block first, with a write to `/dev/rfkill`, because BlueZ answers a
`Powered = true` on a soft-blocked adapter with success and then does nothing. A radio
held off by a hardware switch answers `unavailable` instead of silently failing.

Discovery is one command carrying the state to reach rather than a start/stop pair,
because every call site is a switch writing what it is now.

### `power` commands

| cmd | arguments | maps to |
|---|---|---|
| `set_charge_threshold_enabled` | `enabled` boolean | UPower's `Device.EnableChargeThreshold` on the primary pack |
| `set_profile` | `profile` string | power-profiles-daemon's `ActiveProfile`, one of `power-saver`, `balanced`, `performance` |

`set_profile` is the shell's only writer of power-profiles-daemon. The quick toggle, the
control center's power page and the settings page all read `profiles.active` and write through
`PowerSaving.setProfile`, because a second client of the daemon makes the toggle's write
invisible to the automatic swap that has to undo it on AC.

### `mpris` commands

None. The shell drives its players through `Quickshell.Services.Mpris`; this service is
the read side. Any `cmd` other than `get_state` answers `unknown_command`.

### `lyrics` commands

| cmd | arguments | effect |
|---|---|---|
| `configure` | `online` boolean | whether a track with no lyrics on this computer may be looked up online. Needs no track |
| `lookup` | | looks up the current track once, whatever `online` says |

`online` is false whenever the service starts: at `subscribe`, and again when it comes
back after an `unavailable`. The daemon keeps no setting, so the consumer sends
`configure` with the user's choice after every `subscribe`, and again on the first
`lyrics` `state` that follows an `unavailable`. Until it does, a track with nothing
local stays `needs_consent`. Turning `online` on while the current track is `needs_consent` starts
that track's lookup at once. Turning it off stops the next lookup, not one under way.

`lookup` is consent for one track: the control a consumer shows on `needs_consent`,
`not_found` or `offline`. On those it runs a lookup even when the cache remembers a
not-found. On `local`, `cached`, `online` or `searching` it does nothing and replies
`ok`.

`ok` means the command was taken, not that lyrics were found. The outcome arrives as a
`state`: `searching`, then `online`, `not_found` or `offline`.

| code | |
|---|---|
| `bad_request` | `configure` without a boolean `online`; `lookup` while `track` is null; `lookup` on a track without both a title and an artist |
| `unavailable` | the service stopped between the command arriving and running |
| `unknown_command` | any other `cmd`, including one meant for `mpris` |

### `usage` commands

| cmd | arguments | effect |
|---|---|---|
| `presence` | `idle` boolean, `locked` boolean | whether the session is idle or locked. Neither is counted |

The daemon cannot see either, so the shell says: `idle` is two minutes without input, a
window holding an idle inhibitor (a video playing) not idle; `locked` is the lock screen
up. Both are false whenever the service starts: at `subscribe`, and after a daemon
restart. The daemon keeps nothing of what it was told, so the consumer sends `presence`
after every subscribe and again whenever either changes.

`presence` closes the stretch counted so far and publishes a `state` at once.

| code | |
|---|---|
| `bad_request` | `presence` without both booleans |
| `unknown_command` | any other `cmd` |

## `network` state

| field | type | |
|---|---|---|
| `available` | boolean | NetworkManager answered |
| `version` | string | NetworkManager's own version |
| `wifi` | object | below |
| `ethernet` | boolean | derived: any wired device activated |
| `connected` | boolean | derived: `ethernet`, or wifi enabled and connected |
| `network_name` | string | derived: the name of the connection carrying the default route, else of the first active connection, else `""` |
| `network_strength` | integer | derived: the associated access point's strength, else 0 |
| `captive_portal` | boolean | derived: NetworkManager's connectivity check landed on a login page |

The five derived fields are computed here rather than in JavaScript, which is the whole
point of `network/src/model.rs`. A consumer that recomputes them has reintroduced the bug
the crate's tests cover.

NetworkManager's check is a plain-HTTP fetch of its `ConnectivityCheckUri`, so a network
that blocks outbound port 80 reads `limited` while HTTPS works. While NetworkManager says
`limited`, the daemon tries a TCP connect to the same host on 443, at once and then every
300 s; if it completes, `wifi.status` is `connected` and `connected` is true. A captive
portal answers the HTTP fetch, which the probe never overrides. See `network/src/probe.rs`.

### wifi object

| field | type | |
|---|---|---|
| `enabled` | boolean | the manager's `WirelessEnabled` |
| `status` | string | `disabled`, `disconnected`, `connecting`, `connected`, `limited` |
| `scanning` | boolean | a scan this daemon asked for has not landed |
| `connecting` | boolean | NetworkManager is bringing a wireless connection up, whoever asked for it |
| `networks_by_ssid` | array of access point | one entry per SSID |

`networks_by_ssid` keeps one access point per SSID: the associated one beats the
strongest, the strongest beats the rest, and hidden SSIDs are dropped.

### access point object

| field | type | |
|---|---|---|
| `path` | string | NetworkManager object path, the handle `connect` takes |
| `ssid` | string | lossy UTF-8, for display only |
| `ssid_hex` | string | lowercase hex of the raw bytes, the identity |
| `strength` | integer | 0-100 |
| `frequency` | integer | MHz |
| `band_ghz` | integer | 2, 5 or 6 |
| `hw_address` | string | the BSSID |
| `security` | object | below |
| `active` | boolean | the access point the device is associated with |

**An SSID is `ay` on the wire, not a string.** It is arbitrary bytes and is routinely not
UTF-8. `ssid_hex` is therefore the only safe key for comparison, dedupe or a map; `ssid`
is for drawing and nothing else.

### security object

| field | type | |
|---|---|---|
| `label` | string | space separated tokens, `WPA2 WPA3` and the like |
| `wants_psk` | boolean | a passphrase will be asked for |
| `enterprise` | boolean | 802.1X, needs an identity rather than a passphrase |

Derived from the `Flags` / `WpaFlags` / `RsnFlags` triple, so a consumer can ask whether a
network wants a passphrase before prompting for one.

## `power` state

| field | type | |
|---|---|---|
| `on_battery` | boolean | UPower's own, right at 100% on AC where a charge state cannot be |
| `plugged_in` | boolean | |
| `display` | battery, optional | UPower's aggregate device. Null on a seat with no laptop battery |
| `primary` | battery, optional | the first real pack, else `display` |
| `profiles` | object, optional | null when power-profiles-daemon is off or absent |

The crate reads all of it in one pass, so every consumer shares the one subscription.
The low, critical and full marks are the consumer's: they are a user setting, and nothing
here scores a charge against them.

### battery object

| field | type | |
|---|---|---|
| `state` | string | `unknown`, `charging`, `discharging`, `empty`, `fully-charged`, `pending-charge`, `pending-discharge` |
| `percentage` | number | 0-100, UPower's units |
| `energy_rate` | number | watts |
| `time_to_empty`, `time_to_full` | integer | seconds, 0 when unknown |
| `health` | number, optional | percent of design capacity. Per-pack: the aggregate `display` device reports neither this nor `cycle_count`, so a consumer reads both off `primary` |
| `cycle_count` | integer, optional | sysfs first, `ChargeCycles` after; absent rather than 0 |
| `threshold` | object | below |

### threshold object

| field | type | |
|---|---|---|
| `supported` | boolean | |
| `enabled` | boolean | |
| `start` | integer | percent to resume charging at |
| `end` | integer | percent to stop charging at |

`supported` false covers both a pack without the feature and a UPower below 1.90, which
has no such properties at all.

### profiles object

| field | type | |
|---|---|---|
| `active` | string, optional | `power-saver`, `balanced` or `performance`; null if the daemon names one this build does not model |
| `available` | array of string | |
| `degraded` | string, optional | non-empty names the reason, usually `lap-detected` |

## `brightness` state

| field | type | |
|---|---|---|
| `panels` | array of panel | empty on a seat with no backlight and no DDC monitor, which is a real answer rather than an outage |

### panel object

| field | type | |
|---|---|---|
| `id` | string | the sysfs device for a logind panel, the DRM connector for a DDC one. What a command names |
| `connector` | string, optional | `eDP-1`, `DP-1`. What `Quickshell.screens` calls the same output |
| `backend` | string | `logind` or `ddc` |
| `brightness` | number | 0..1 of `raw_max`. What every consumer binds to |
| `raw_max` | integer | the panel's own maximum |

`connector` is optional because a backlight whose sysfs `device` link does not name a DRM
connector cannot be matched to a screen; it is still controllable by `id`.

A brightness key pressed outside the shell moves the panel too, so the state follows
sysfs through `POLLPRI` on `actual_brightness` rather than only the writes this daemon
made. Where that cannot be opened it falls back to a 2 s poll.

## `bluetooth` state

| field | type | |
|---|---|---|
| `available` | boolean | derived: any adapter at all. A seat with none is a working seat |
| `powered` | boolean | derived: the default adapter's `powered` |
| `discovering` | boolean | derived: the default adapter's `discovering` |
| `connected` | boolean | derived: any device connected, on any adapter |
| `connected_count` | integer | derived: how many devices are connected |
| `adapter` | adapter, optional | the default one, the first BlueZ lists. Null on a seat with none |
| `devices` | array of device | every device on every adapter, paired or merely seen |
| `rfkill` | object | below |

Ordering the device list is presentation and stays with the consumer; the fields to order
by are all here.

### adapter object

| field | type | |
|---|---|---|
| `path` | string | `/org/bluez/hci0` |
| `id` | string | `hci0`, the name `rfkill list` and `bluetoothctl` print |
| `address` | string | |
| `name` | string | |
| `alias` | string | the writable one, what the seat calls itself to other devices |
| `powered` | boolean | |
| `power_state` | string | `on`, `off`, `off-enabling`, `on-disabling`, `off-blocked`, `unknown` |
| `discoverable` | boolean | |
| `discovering` | boolean | |
| `pairable` | boolean | |

`power_state` is `Adapter1.PowerState`, and `powered` alone cannot stand in for it: a
controller that refuses the mgmt command leaves `powered` true and this at `off`, which is
exactly how a wedged Intel controller reads. `off-blocked` is the rfkill case arriving
from BlueZ's side rather than the kernel's.

### device object

| field | type | |
|---|---|---|
| `path` | string | what a command names |
| `name` | string, optional | absent where BlueZ never learned one |
| `alias` | string | always set, falling back to the address with dashes |
| `paired` | boolean | |
| `connected` | boolean | |
| `icon` | string, optional | the freedesktop name, `audio-headset`, `input-keyboard` |
| `battery` | integer, optional | `org.bluez.Battery1.Percentage`, 0..100 |

`name` and `alias` are both sent because a consumer needs to show one and test the other:
one that sorts MAC-shaped names last tests `name`, because `alias` falls back to that
shape precisely when `name` is absent.

### rfkill object

| field | type | |
|---|---|---|
| `soft_blocked` | boolean | any bluetooth switch soft-blocking. Clearable in software |
| `hard_blocked` | boolean | any bluetooth switch hard-blocking. A physical kill switch |
| `entries` | array of rfkill entry | every switch, of every kind |

### rfkill entry object

| field | type | |
|---|---|---|
| `index` | integer | `/sys/class/rfkill/rfkillN` |
| `kind` | string | `all`, `wlan`, `bluetooth`, `uwb`, `wimax`, `wwan`, `gps`, `fm`, `nfc`, `other` |
| `name` | string, optional | `tpacpi_bluetooth_sw`, `hci0`, `phy0`. From sysfs, absent if the switch vanished |
| `soft_blocked` | boolean | |
| `hard_blocked` | boolean | |

The wifi switches are in `entries` too, because the kernel replays every switch when
`/dev/rfkill` is opened and dropping the ones this service does not act on would be
inventing a filter. `soft_blocked` and `hard_blocked` at the top are the bluetooth ones
only, which is the same type-wide test `rfkill unblock bluetooth` makes.

A seat where `/dev/rfkill` cannot be opened publishes an empty `entries` and both flags
false. That is a bluetooth toggle that cannot be trusted rather than a service that failed
to start, so it is a `state` and not an `unavailable`.

## `hyprland` state

| field | type | |
|---|---|---|
| `windows` | array of client | `hyprctl clients -j` |
| `workspaces_numbered` | array of workspace | the workspaces with ids 1 to 100 |
| `active_workspace` | workspace, optional | `hyprctl activeworkspace -j` |
| `active_window` | client, optional | `hyprctl activewindow -j`, null when nothing is focused |
| `monitors` | array of monitor | `hyprctl monitors -j` |
| `layers` | object | monitor name to `{levels: {level: [layer surface]}}`, `hyprctl layers -j` |

**The client, workspace, monitor and layer surface objects are Hyprland's own JSON, field
for field, `initialClass` and `monitorID` and `activeWorkspace` included.** This is the one
service whose objects are not renamed into this protocol's style, because every consumer
of them reads them as `hyprctl -j` prints them. The compositor's schema is the schema;
`hyprland/src/model.rs` is where it is written down.

A lock screen parks a workspace at 2147483646 and a scratchpad at a negative id; a bar
drawing workspaces wants neither, so only ids 1 to 100 are sent.

Maps of these, window by address and workspace by id, are built by the consumer from the
arrays rather than sent. They are the same objects under another key, and sending them
would put every client on the wire twice on every window event.

`get_state` is the whole command surface, and `active_window` being null is a real answer
rather than a gap: it is what the compositor reports with nothing focused.

## `mpris` state

| field | type | |
|---|---|---|
| `active` | string, optional | the `bus_name` of the player the shell is talking about, null when there is none |
| `reason` | string | why that one: `nothing`, `only`, `playing` (it is playing and the others are not), `most_recently_active` (nothing is playing, and it last changed anything). `pinned` is reserved: nothing on this wire pins a player yet |
| `players` | array of player | every player on the session bus. Empty is a seat with nothing playing, which is a `state`, not an outage |

`active` is chosen by the rule in `mpris/src/priority.rs`.
A copy of another player's bus, a browser's own while plasma-browser-integration carries
the same playback, playerctld, or a per-instance mpd bus, stays in `players` and is never
`active`.

No session bus is `unavailable` with `no_bus`. Losing the one it had is `unavailable`
with `disconnected`, and the service reconnects with the usual backoff.

### player object

| field | type | |
|---|---|---|
| `bus_name` | string | `org.mpris.MediaPlayer2.<name>`, what every command's `player` names |
| `identity` | string | the player's `Identity`, else the part of `bus_name` after `org.mpris.MediaPlayer2.` |
| `desktop_entry` | string, optional | `DesktopEntry` |
| `status` | string | `playing`, `paused` or `stopped`. Anything else a player says is `stopped` |
| `title` | string, optional | `xesam:title` |
| `artists` | array of string | `xesam:artist`, empty when the player names none. A bare string from the player is a list of one |
| `album` | string, optional | `xesam:album` |
| `art_url` | string, optional | `mpris:artUrl` as sent: `file://`, `http(s)://` or `data:`. Nothing here fetches it |
| `url` | string, optional | `xesam:url` |
| `length_us` | integer, optional | `mpris:length`, microseconds. Null for a stream with no length |
| `track_id` | string, optional | `mpris:trackid` |
| `can_play`, `can_pause`, `can_go_next`, `can_go_previous`, `can_seek` | boolean | the player's own `Can*`, false where it exports none |
| `position` | object | below |

An optional field is null where the player exports nothing or an empty string. A
metadata key of the wrong type is dropped on its own, never the track with it: a player
that sends `mpris:length` as a string still has a title.

### position object

| field | type | |
|---|---|---|
| `position_us` | integer | microseconds into the track, at the moment `at_ms` names |
| `at_ms` | integer | wall-clock Unix milliseconds of the moment `position_us` was read |
| `rate` | number | playback speed, `1.0` normal |
| `advancing` | boolean | the player is playing. False while paused or stopped |

This is an anchor, not a reading. While `advancing` the position now is

```
position_us + (Date.now() - at_ms) * 1000 * rate
```

and otherwise `position_us`. Clamp the result to `0..length_us` when `length_us` is
known. plasma-browser-integration can keep claiming to play after a tab's media has
ended, and its interpolated position then runs past the end of the track.

**There is no heartbeat.** `Position` is the one MPRIS property the spec exempts from
`PropertiesChanged`. Here the anchor is taken again only when something invalidates it:
a status change, a rate change, a new track, or the player's `Seeked` signal. Between those the
interpolation is exact, so ten seconds of playback with nothing on the bus put nothing on
stdout. A consumer drawing a seek bar runs its own frame clock off the anchor.

An anchor that has not moved is sent with the same `at_ms` every time, in every `state`
and every `get_state`. The wall-clock time is taken once, when the anchor is, so an
unchanged `position` object compares equal and a consumer can tell a new anchor from an
old one by comparing it. A change the wire does not carry, such as a player's volume,
sends no `state` at all.

`at_ms` is wall clock, so it is compared with `Date.now()` and not with a monotonic
clock. Across a suspend a player still claiming to play has not moved while the wall
clock has, until its next anchor.

## `lyrics` state

| field | type | |
|---|---|---|
| `track` | object, optional | the track the lyrics are for, below. Null when `status` is `none` |
| `status` | string | below |
| `synced` | boolean | the lines carry times. False for plain lyrics and whenever `lines` is empty |
| `lines` | array of line | in display order. Empty unless `status` is `local`, `cached` or `online` |
| `index` | integer | the current line, `-1` before the first, with no lines, and always for plain lyrics |
| `source` | string, optional | `sidecar`, `cache` or `lrclib`, where `lines` came from. Null when `lines` is empty |

| status | |
|---|---|
| `none` | nothing is playing, or the active player names neither a title nor a url |
| `local` | from the `.lrc` beside the track: its `file://` url, percent-decoded, with the extension replaced by `.lrc`. `source` is `sidecar` |
| `cached` | from an earlier lookup, read from the cache. `source` is `cache` |
| `online` | just looked up, and written to the cache. `source` is `lrclib` |
| `searching` | a lookup is under way |
| `needs_consent` | nothing on this computer, and `online` is false. Nothing has been sent |
| `not_found` | the lookup found none, or the cache remembers that it did, or the track has no `.lrc` and lacks the title and artist a lookup needs |
| `offline` | the lookup failed: curl could not run or connect, no answer in 10 s, or any answer but 200 and 404 (429 and 5xx included). Not remembered; `lookup` tries again |

Local comes first, then the cache, then the network: a track with lines in an `.lrc`
beside it is never looked up, whatever `online` says. An empty `.lrc` counts as none.

### track object

| field | type | |
|---|---|---|
| `bus_name` | string | the player followed, always `mpris`'s `active` |
| `title` | string, optional | `xesam:title` |
| `artist` | string, optional | the first of the player's `artists`, the only one a lookup sends |
| `length_us` | integer, optional | `mpris:length` |

### line object

| field | type | |
|---|---|---|
| `t_ms` | integer, optional | when the line starts, milliseconds into the track, with the file's `[offset:]` applied. Null in plain lyrics |
| `text` | string | the line, trimmed, in the file's own script (Khmer is passed through untouched). `""` is a timed rest |

Lyrics are LRC. `[mm:ss.xx]` and `[mm:ss.xxx]` both read as milliseconds; a line with
several tags is repeated at each; `[offset:+ms]` shows every line that much sooner and
a negative one later; other `[key:value]` headers are dropped; a line whose time tag is
malformed is dropped; `lines` is sorted by `t_ms`. A file with no time tags at all is
plain lyrics: its lines in order, `synced` false, `t_ms` null and `index` -1. CRLF and a
byte-order mark are read like plain newlines, and a file that is not UTF-8 is read with
U+FFFD for what is not.

The lyrics follow the `mpris` service's `active` player over the same session bus
connection and the same anchors: subscribing to both opens one connection, and
subscribing to `lyrics` alone opens it too. `lyrics` is `unavailable` exactly when, and
for the same `reason`, as `mpris` would be: `no_bus` without a session bus,
`disconnected` on losing it.

`index` moves on a timer the daemon sets for the moment the next line starts, from the
anchor, and sets again whenever the anchor moves: play, pause, a new track, `Seeked`. A
line change is one `state`, at most the debounce (100 ms) after the
line starts. Nothing is emitted between lines, while paused, or after the last line.
Every such `state` carries `lines` again, as every snapshot does. A consumer that wants
the line to the frame computes it from `mpris`'s anchor and `t_ms`.

Lookups are kept in `$XDG_CACHE_HOME/koompi/lyrics/`, else `~/.cache/koompi/lyrics/`:
`<key>.lrc` holds the lyrics as they came, and `<key>.none` the Unix second a lookup
found none, which is believed for 7 days. The key is a hash of the first artist and the
title, with case and runs of whitespace folded, and the length rounded to the second.

**Consent.** The daemon reaches the network for lyrics in exactly two cases: a `lookup`,
for the track current when it arrives, and `configure` with `online` true, for every
track after it that has nothing on this computer. Without one of them no process is
started and no socket opened, and the state says `needs_consent`. A lookup is one HTTPS
GET to LRCLIB's `/api/get`, whose URL is the single constant `ENDPOINT` in
`lyrics/src/online.rs`, made by `curl -q --proto =https` so no `~/.curlrc` can add to
it. It sends `track_name` (the title), `artist_name` (the first artist), `album_name`
when the player names an album, and `duration` (the length in whole seconds, when it is
1 to 3600), and nothing else: no path or url, no other artist, no player, no account.
The User-Agent is `koompi-lyrics/<version> (https://github.com/koompi/koompi-desktop)`,
the same on every install, because LRCLIB asks clients to name themselves. A track
change or an `unsubscribe` kills a lookup under way, and its answer is neither shown nor
cached. `KOOMPI_LYRICS_FETCH` names a program to run instead of `curl`, with the same
arguments; the tests use it, and nothing in them reaches the network.

## `usage` state

How long each app had focus, by local calendar day.

| field | type | |
|---|---|---|
| `day` | string | today, `yyyy-mm-dd` in the local zone. What `today` is for |
| `today` | array of spent | today's classes, most first |
| `days` | array of day total | the last 7 days, oldest first, ending with today. Always 7 |
| `week` | array of spent | the last 7 days per class, most first |
| `ranking` | array of string | classes by focus over the last 14 days weighted by age, most first: today counts four times, the six days before twice, the week before once. A class under 60 weighted seconds is left out; at most 24 |

### spent object

| field | type | |
|---|---|---|
| `class` | string | the window class, as `hyprland`'s `active_window.class` names it |
| `seconds` | integer | whole seconds. A class under one second is left out |

### day total object

| field | type | |
|---|---|---|
| `day` | string | `yyyy-mm-dd` |
| `seconds` | integer | every class on that day |

**What counts.** One second of wall time is one second for the class of the focused
window, read from the same Hyprland connection `hyprland` publishes (subscribing to both
opens one). Nothing is counted with no window focused, no compositor answering, a window
with no class, or the session idle or locked (see `presence`). A layer surface such as a
launcher never has focus in Hyprland's sense, so the shell's own surfaces count as the
window under them.

The open stretch is closed and credited every 10 s and on every focus or presence change.
A stretch in which the wall clock moved more than 2 s further than the monotonic clock,
or backwards, is a suspend or a clock being set, and none of it is credited. A stretch
across midnight is split between the two days.

**When it is sent.** Once a minute, at once on `presence`, and within 10 s of midnight,
when `day` rolls over without a restart. A `state` is the count as of that moment:
`get_state` re-sends the last one rather than counting up to now. Never `unavailable`:
with no compositor nothing is focused, and the days counted so far are still a state.

**What is kept.** `$XDG_STATE_HOME/koompi/usage.json`, else
`~/.local/state/koompi/usage.json`: `{"version": 1, "days": {"yyyy-mm-dd": {class:
seconds}}}` for the last 35 days, and nothing else: no window title, no path, no time of
day. It is written whole and renamed into place at most once a minute, on `unsubscribe`
and when the daemon exits on `quit` or a closed stdin. A daemon killed outright loses at
most the last minute. A file that cannot be read as this is moved to `usage.json.corrupt`
and counting starts afresh. Deleting the file while the daemon runs forgets the days it had
read only until its next write; to forget them, delete it with the shell stopped.
