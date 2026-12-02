# KnockKnock

Knock twice or three times on your MacBook's palm rest to run something: play/pause, a Shortcut, an app, a keystroke or a shell command.

It uses the accelerometer and gyroscope built into Apple Silicon MacBooks, so it reacts to knocks, not to sound.

## How it works

- **knockd** is a small background service that runs as root, because macOS only lets root read the motion sensor. It detects single knocks and streams them over a local socket (`/var/run/knockknock.sock`, open to logged-in users only). It never runs your actions.
- **KnockKnock.app** is a menu bar app that runs as you. It groups knocks into patterns (×2, ×3) and runs the action you set.

Two triggers: **Knock twice** and **Knock 3 times**.

## Install

Needs an Apple Silicon MacBook, macOS 15 or later, and Xcode or the Swift toolchain.

```sh
./scripts/install.sh
```

This builds everything, installs the service (asks for your password once) and opens the app. A hand icon appears in the menu bar. Click it and pick what each trigger does from the dropdown. The ▶ button tries it. That's all.

If you pick a key press (play/pause, volume, screenshot), the app asks for Accessibility permission once.

Remove it with `./scripts/uninstall.sh` (add `--all` to delete your settings too).

## Actions

The dropdown has media keys, screenshot, lock screen, any of your Shortcuts, and an app picker. **Something else…** takes:

| Type | Example |
| --- | --- |
| Command | `open -g raycast://extensions/...` or `say hello` (runs with `zsh -lc` as you) |
| Keys | `cmd+shift+4`, `ctrl+opt+right`, `playpause` |
| App or link | `Safari`, `~/Notes/todo.md`, `https://example.com` |

## Tuning and debugging

- **Sensitivity** (under **More**): a knock counts when the live meter passes the red line.
- **Typing and clicking** shake the chassis too, so knocks within about 0.3 s of a key press or click are ignored.
- **Moving the Mac** pauses detection.
- **Knock log**: `~/Library/Logs/KnockKnock.log` lists every knock and pattern, and says why nothing fired when nothing did (too slow, too many knocks, just typed, no action set).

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
