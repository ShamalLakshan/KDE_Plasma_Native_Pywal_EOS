# KDE Plasma + Pywal + Kitty: Rice

| | | |
|:---:|:---:|:---:|
| ![Screenshot 1](screenshots/Screenshot_20260831_111715.png) | ![Screenshot 2](screenshots/Screenshot_20260831_111733.png) | ![Screenshot 3](screenshots/Screenshot_20260831_111808.png) |
| ![Screenshot 4](screenshots/Screenshot_20260831_112126.png) | ![Screenshot 5](screenshots/Screenshot_20260831_112147.png) | ![Screenshot 6](screenshots/Screenshot_20260831_112243.png) |
| ![Screenshot 7](screenshots/Screenshot_20260831_112316.png) | ![Screenshot 8](screenshots/Screenshot_20260831_112416.png) | ![Screenshot 9](screenshots/Screenshot_20260831_112431.png) |


### This guide provides a complete, natively integrated dynamic theming setup for KDE Plasma (Wayland/X11) and the Kitty terminal using Pywal.
> Kitty is used in place of default konsole, i couldn't get konsole to read the color file with transparecy properly after every startup. So i decided to fallback to kitty. which also fixed some rendering and positioning issues i had with powerlevel10k on konsole.

What i already have installed:
- zsh + powerlevel10k
- krohnkite (KDE tiling manager)(KWin Scripts)
- pywal-vscode extension to automatch colors.

Unlike standard Pywal dotfiles that rely on X11 workarounds (like feh or xrdb) which break KDE transparency and D-Bus APIs, this setup calculates WCAG-safe contrast, generates a native KDE ```.colors``` file, applies window title bar theming, and dynamically reloads Kitty splits without screen tearing or losing background blur.

## Prerequisites
- Ensure you have the following installed on your system (e.g., Arch Linux/EndeavourOS):
```
python-pywal16, imagemagick, kitty, vim
```

- Make sure ~/.local/bin is in your shell's $PATH so the system can find your custom scripts. Add this to your ~/.zshrc or ~/.bashrc:
```bash
export PATH="$HOME/.local/bin:$PATH"
```

## Kitty config
File Location: `~/.config/kitty/kitty.conf` and `~/.config/kitty/scrollback-vim.sh`
- [kitty.conf](./kitty/kitty.conf)
- [scrollback-vim.sh](./kitty/scrollback-vim.sh)

- Configures Kitty to load Pywal's dynamic colors (`~/.cache/wal/colors-kitty.conf`), sets `background_opacity 0.75` with dynamic opacity enabled, and sets up terminal window splits (`Ctrl+Shift+9` / `Ctrl+Shift+0`, navigation via arrows or `Ctrl+Shift+H/J/K/L`).
- Adds `Ctrl+Backspace` word deletion, remapped scrollback bindings (`Alt+Shift+H/J/K`), and a custom Vim-based scrollback pager (`scrollback-vim.sh`) for keyboard-driven text selection and copying.
- Make the pager executable (`chmod +x ~/.config/kitty/scrollback-vim.sh`) and update the path in `scrollback_pager` if restoring under a different username.

## KDE Generator
File: `~/.local/bin/pywal-to-kde`
- A Python script that reads `~/.cache/wal/colors.json` and writes a native KDE color scheme to `~/.local/share/color-schemes/Pywal.colors`.
- Keeps KDE surface backgrounds (`Window`, `View`, `Button`, `Tooltip`, `Complementary`, and `Header`) dark by blending `background` and `foreground` instead of using bright `color8`.
- Tames `[Colors:Selection]` background and verifies WCAG contrast (`>= 5.0:1` for selection, `>= 4.5:1` for muted/inactive and semantic foregrounds) so bright pywal accents don't collapse text readability.
- [pywal-to-kde](./kde/pywal-to-kde)

- Create the file, and give permissions: `chmod +x ~/.local/bin/pywal-to-kde`

## Master Script
File: `~/.local/bin/wal-kde`
- The primary script. It generates the 16-color Pywal palette (`wal -i "$WALLPAPER" -n -q --cols16 lighten --saturate 0.4 --contrast 3.0`), converts it via `pywal-to-kde`, applies the `Pywal` color scheme and wallpaper to Plasma, and sends `USR1` to reload all open Kitty windows.
- [wal-kde](./wal-kde)

Give necessary permissions: `chmod +x ~/.local/bin/wal-kde`

--- 
After the setup of everything, we need to tackle the problem of wallpaper slideshows.. since the scripts cannot read the wallpapers set by the KDE wallpaper settings/menu, we need to implement our own wallpaper slideshow to work with the above implementations of everything


## Wallpaper Slideshow
To automate the wallpaper changes without relying on KDE's built-in slideshow (which doesn't trigger Pywal), we use a custom bash script paired with a Systemd user timer. This ensures zero idle battery drain while automatically updating your entire system's theme on a schedule.

### 1. The Slideshow Script
File: `~/.local/bin/wal-slideshow` ([wal-slideshow](./wal-slideshow))
- Grabs a random image from your designated wallpapers folder and feeds it into the `wal-kde` master script. 
*(Note: Change `WALLPAPER_DIR` inside the script to match your actual wallpaper folder path).*

```bash
#!/usr/bin/env bash

WALLPAPER_DIR="$HOME/Pictures/Wallpapers"

# Find a random image file (jpg, png, webp)
RANDOM_WALL=$(find "$WALLPAPER_DIR" -type f \( -iname "*.jpg" -o -iname "*.jpeg" -o -iname "*.png" -o -iname "*.webp" \) | shuf -n 1)

if [ -n "$RANDOM_WALL" ]; then
    "$HOME/.local/bin/wal-kde" "$RANDOM_WALL"
fi

```

Give necessary permissions: `chmod +x ~/.local/bin/wal-slideshow`

### 2. Systemd Automation

Instead of a heavy background daemon, a lightweight Systemd timer handles the scheduling.

Create the Service File at `~/.config/systemd/user/wal-slideshow.service` ([wal-slideshow.service](./systemd/wal-slideshow.service)):

```ini
[Unit]
Description=Rotate Wallpaper and Pywal Theme

[Service]
Type=oneshot
ExecStart=%h/.local/bin/wal-slideshow

```

Create the Timer File at `~/.config/systemd/user/wal-slideshow.timer` ([wal-slideshow.timer](./systemd/wal-slideshow.timer)):
*(You can change `30min` to your preferred interval, e.g., `1h` or `15min`)*

```ini
[Unit]
Description=Timer for Wallpaper Slideshow and Pywal Colors

[Timer]
OnBootSec=1min
OnUnitActiveSec=30min
Persistent=true

[Install]
WantedBy=timers.target

```

**Enable and start the timer:**

```bash
systemctl --user daemon-reload
systemctl --user enable --now wal-slideshow.timer

```

## Additional Adjustments/Content

To make sure KDE Plasma doesn't fight against the Pywal scripts, you need to verify a couple of native GUI settings:

1. **Wallpaper Type:**
Right-click your desktop -> **Configure Desktop and Wallpaper...**
Make sure the **Wallpaper Type** is set to **Image**, not *Slideshow*. Our Systemd timer handles the rotation natively now.
2. **Window Titlebars / Accent Colors:**
Open **KDE System Settings** -> **Appearance** -> **Colors**.
Under the Accent Color section, ensure **"Apply accent color to window titlebars"** is **UNCHECKED**. If this is checked, KDE will overwrite the `[Colors:Header]` rules we generated in the Python script.
Also note **"Use accent color from wallpaper"**: when enabled, KDE overrides `[Colors:Selection]` and active accent highlights using its wallpaper picker while keeping the dark surface colors from `Pywal.colors`; uncheck it if you want `pywal-to-kde` to control selection and accent colors directly.
3. **Reloading after editing `Pywal.colors`:**
`plasma-apply-colorscheme Pywal` skips reloading if `Pywal` is already the active color scheme. After manual edits to `pywal-to-kde`, briefly switch schemes (`plasma-apply-colorscheme BreezeDark && plasma-apply-colorscheme Pywal`) to force Plasma to re-read `~/.local/share/color-schemes/Pywal.colors`.

---

### 1. Beware that some external KDE themes and there components does not read from the colors files... therefore, the titlebar and other OS elements might not adapt to the colors file colors. make sure to select options that support the colors from the Global Theme elements. (Default Breeze should work fine...)
![](./screenshots/WindowDecorations.png)

### 2. Some of the scripts/files do not have an extension intentionally. the inline /bin/bash/xxxxx will handle this properly without the extension...

### Manual Commands

Since `~/.local/bin` is in your `$PATH`, you can manage your theme on the fly directly from Kitty:

* **Pick a random wallpaper instantly:**
```bash
wal-slideshow

```


* **Set a specific wallpaper manually:**
```bash
wal-kde ~/Pictures/Wallpapers/your-image.jpg

```

### Resource Usage

This entire setup is **event-driven**. When the wallpaper isn't changing, the scripts consume **0% CPU and < 1MB RAM**. The theming only takes ~2 seconds of processing power every 30 minutes, meaning this "rice" has virtually zero impact on the laptop's battery life since it is really important to me to keep this effecient as possible. 
