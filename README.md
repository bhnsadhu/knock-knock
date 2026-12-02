# KnockKnock

Knock twice or three times on your MacBook's palm rest, left or right of the trackpad, to run something: an Apple Shortcut, a shell command, a keystroke, or opening an app or URL.

It uses the accelerometer and gyroscope built into Apple Silicon MacBooks, so it reacts to knocks, not to sound.

## How it works

- **knockd** is a small background service that runs as root, because macOS only lets root read the motion sensor. It detects single knocks and streams them over a local socket (`/var/run/knockknock.sock`, open to logged-in users only). It never runs your actions.
- **KnockKnock.app** is a menu bar app that runs as you. It groups knocks into patterns (×2, ×3), works out left or right from your calibration, and runs the action you set.

Four triggers: **Left ×2, Left ×3, Right ×2, Right ×3**.

## Install

Needs an Apple Silicon MacBook, macOS 15 or later, and Xcode or the Swift toolchain.

```sh
./scripts/install.sh
```

This builds everything, installs the service (asks for your password once) and opens the app. A hand icon appears in the menu bar. Everything is in its popup, under three tabs:

1. **Settings → Accessibility → Grant.** Needed for keystroke actions and for ignoring knocks while you type.
2. **Left / Right → Start.** Knock 8 times on the left palm rest, then 8 times on the right. It saves as soon as you finish. Until you calibrate, every knock counts as left.
3. **Triggers:** pick an action for each pattern, then click **Test**.

Remove it with `./scripts/uninstall.sh` (add `--all` to delete your settings too).

## Actions

| Type | Example |
| --- | --- |
| Shortcut | `Toggle Focus` (pick from the list) |
| Shell | `open -g raycast://extensions/...` or `say hello` (runs with `zsh -lc` as you) |
| Keystroke | `cmd+shift+4`, `ctrl+opt+right`, `playpause`, `next`, `volumeup`, `mute` |
| Open | `Safari`, `~/Notes/todo.md`, `https://example.com` |

## Tuning and debugging

- **Sensitivity**: the live meter at the top of the popup shows how hard each knock lands against the red threshold line.
- **Typing and clicking** shake the chassis too, so knocks within about 0.3 s of a key press or click are ignored.
- **Moving the Mac** pauses detection.
- **Knock log**: `~/Library/Logs/KnockKnock.log` lists every knock and pattern, and says why nothing fired when nothing did (too slow, too many knocks, just typed, no action set).
- **Only one side set up?** If a count has an action on one side only, a knock on either side fires it.

Try the detector from a terminal (stop the service first, or it will keep the sensor busy):

```sh
swift build -c release
sudo .build/release/knockd --probe     # raw sensor values once a second
sudo .build/release/knockd --detect    # each knock, plus grouped ×2 / ×3 patterns
```

Service log: `/var/log/knockd.log`. Tests: `swift test`.

## Notes

- The motion sensor is undocumented Apple hardware (`AppleSPUHIDDevice`, vendor usage page `0xFF00`). A macOS update could change it.
- The app is signed ad hoc, so macOS may ask you to grant Accessibility again after each rebuild.
