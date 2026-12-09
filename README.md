# Spotify for Omarchy

A Spotify now-playing bar widget for the Omarchy shell: always-visible icon
in the right section, click for a popup with centred title/artist,
click-to-seek progress with elapsed/total times, a full-width row of three
square previous/play-pause/next buttons flush to the popup edges, and a
top-right button that opens Spotify.

Middle-click toggles playback, scroll switches tracks. With Spotify closed,
clicking the icon launches it.

## Install

```bash
omarchy plugin add https://github.com/connorhart99/omarchy-spotify --enable
omarchy bar put connor.spotify --section right
```

## Summon it like a panel

```bash
omarchy-shell shell toggle connor.spotify
omarchy-shell connor.spotify toggle
```

Optional extras:

- Launcher entry (Super+Space → "Now Playing"): add to
  `~/.config/omarchy/extensions/omarchy-menu.jsonc`:

  ```jsonc
  "now-playing": {"icon":"󰓇","label":"Now Playing","aliases":["spotify","spotify widget"],"description":"Spotify controls","action":"omarchy-shell shell toggle connor.spotify"},
  ```

- Hotkey in `~/.config/hypr/bindings.lua`:

  ```lua
  o.bind("SUPER + ALT + S", "Spotify now playing", { panel = "connor.spotify" })
  ```

## Opening Spotify

The top-right button mirrors a focus-or-launch shortcut: it unparks the
existing window onto the current workspace as a normal tile and focuses it
(launching Spotify if closed), instead of using MPRIS `raise()` — which
surfaces a parked window outside the tile layout. With the usual
park-on-close hotkey (Super+W/Q), the window parks again on close.
