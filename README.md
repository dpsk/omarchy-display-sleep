# Display Sleep

Omarchy shell service plugin. While the bar's **Stay Awake** toggle is on, it
turns the displays off (DPMS) after 10 minutes without input, without locking
or suspending, so background work keeps running and an OLED panel is not left
lit. With Stay Awake off it never turns them off and Omarchy's own
`idle.screensaver` and `idle.lock` settings apply.

A personal plugin: not listed in the plugin marketplace, shared in case it is
useful to someone else.

## Behaviour

- Any keyboard or mouse input wakes the displays.
- Wayland idle inhibitors (video players, etc.) keep the displays on.
- App inhibits held over D-Bus `org.freedesktop.ScreenSaver` (Steam games,
  browsers playing video), as reported by `omarchy-shell idle status`, also
  keep the displays on. Gamepad input never reaches the compositor's idle
  timer, so this is what stops the screen from going dark in the middle of a
  controller game. A game that takes no inhibit (some non-Steam launchers and
  emulators) still gets the displays turned off after 10 minutes.
- Steam drops and re-takes its inhibit for a few minutes at a time, so the
  displays go off only after eight consecutive inhibit-free checks, 30 seconds
  apart. The idle monitor fires three and a half minutes early to keep the
  total at 10 minutes. Polling continues while the displays are off, so an
  app taking an inhibit (a controller picked up again) wakes them within
  about 30 seconds.

The timings are the `timeoutSeconds`, `checkIntervalSeconds` and
`clearChecksNeeded` properties at the top of `Service.qml`.

## Install

```sh
omarchy plugin add https://github.com/dpsk/omarchy-display-sleep --enable
```

To update an installed copy from a working tree, run `make dev`, then
`omarchy restart shell` (the service is `keepLoaded`, so a hot reload keeps the
old instance).

## Requirements

Omarchy 4 with `omarchy-shell` (tested on 4.6), plus `jq`.

## Debugging

```sh
journalctl -b | grep display-sleep
```

## License

MIT
