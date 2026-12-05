# Changelog

All notable changes are documented here.

The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Added

- `configs/picom/picom.conf`: shadows and fading for the tiling session, with
  no blur, transparency or corner radius. `.xinitrc` starts picom when it is
  installed; `TFOP_COMPOSITOR=none` keeps a bare session.
- Daily app set in `install.sh`: zathura with the poppler backend for PDF and
  EPUB, nsxiv for images, mpv for audio and video, `p7zip-full`/`unzip`/`zip`,
  `fonts-liberation` and `fonts-dejavu-core`, pulsemixer, pavucontrol,
  nm-connection-editor, bluez and cups. All of it is optional.
- `TFOP_OFFICE=light|full|none`: AbiWord and Gnumeric by default, LibreOffice
  Writer and Calc with `full`, nothing with `none`.
- `configs/zathura/zathurarc` and `configs/mpv/mpv.conf` on the darkmatter
  palette, deployed with the rest of the configs.
- `install.sh` sets zathura, nsxiv and mpv as the default PDF, image and media
  handlers with `xdg-mime`, writing `~/.config/mimeapps.list`.
- dwm gaps: `gappx = 8` in `configs/dwm/config.h`, applied by `tile()` and
  `monocle()` in the vendored dwm tree. Windows get an outer gap from the
  screen edge and an inner gap between clients.
- Bar and frame polish: `vertpad = 6` floats the bar below the top edge and
  `borderpx = 2` gives the focused window a visible red frame. The side inset
  stays 0 because the status2d patch positions the status text from the monitor
  width, so a sidepad would clip it.
- `configs/cava/config`: audio visualiser on the palette gradient, 48 bars at
  30 fps, `super+Shift+v`.
- `configs/fastfetch/config.jsonc`: short system summary without a logo,
  `super+Shift+i`.
- `configs/dwm/power.sh`: dmenu session menu for lock, suspend, reboot,
  shutdown and logout, with logind and plain init fallbacks.
- Neovim start screen: a scratch buffer with the palette and the main keymaps,
  shown only for an interactive launch with no file argument.
- The bash prompt uses truecolor palette values instead of 256-color indexes.
- New keys: `super+Shift+p` for zathura, `super+Shift+m` for pulsemixer,
  `super+Shift+a` for pavucontrol, `super+Shift+v` for cava, `super+Shift+i`
  for fastfetch and `super+Shift+x` for the session menu.
- `verify.sh` checks the new configs, the gaps wiring, the session menu and the
  default handlers.
- `configs/xinit/session.sh`, installed as `/usr/local/bin/tfop-session`: dunst,
  picom, the sound server and slstatus start inside the dbus session and then
  exec dwm. Notifications and portals now share one bus address.
- `test.sh`: one-shot tester for a real machine. It prints the distro, kernel,
  init system and X server, runs the verifier, probes Neovim, dunst, cava, mpv,
  zathura, picom and fastfetch, writes `tfop-report-<date>.txt` and prints the
  manual checklist. Exits nonzero only on FAIL.
- PulseAudio is installed on apt systems without PipeWire, so the mixer keys,
  pavucontrol and Firefox have a working sink. `xsecurelock` is installed for
  the session menu.
- `super+Shift+z` zooms the focused window. `super+Return` stays the terminal.

- `vendor/dwm-6.5` (stock dwm plus
  `patches/status2d-barpadding-20241018.diff`) and `vendor/slstatus-1.1`,
  both built by the installer. The bar is now fed by slstatus writing status2d
  colour codes into the root window name.
- `configs/slstatus/config.h`: battery (auto-discovered), RAM, CPU, disk,
  Wi-Fi (auto-detected) and clock segments. A segment returns an empty string
  when its hardware or sensor is missing, so there is no `n/a` noise.
- `configs/firefox/user.js`, `chrome/userChrome.css` and
  `chrome/userContent.css`: darkmatter red toolbar, tabs, menus, about: pages
  and scrollbars. `install.sh` deploys them into every existing profile and
  seeds a default profile on a fresh home.
- XLibre support. On Debian and Devuan the installer adds the project key and
  the `xlibre-deb.sources` deb822 entry itself, checks that the release suite
  exists, then installs `xlibre`. `TFOP_XSERVER=auto|xlibre|xorg` and
  `--xlibre`/`--xorg` select the X server; `--xorg` leaves the third-party
  source out. Auto falls back to Xorg when the repository, key or suite is
  missing, so a network problem never breaks the install.
- Release backports. The installer adds `<codename>-backports` when the release
  publishes it and writes `/etc/apt/preferences.d/tfop-backports.pref`, pinning
  `neovim` and `firefox-esr` at priority 500. `TFOP_BACKPORTS=0` skips both.
- OpenRC and sysvinit support. The installer detects the init system, writes
  `/etc/default/zramswap` plus an OpenRC or sysvinit script, and enables
  `zramswap` with `rc-update` or `update-rc.d`. It also enables `dbus`,
  `elogind` and `tlp` when their scripts exist.
- `elogind` as an optional package for seat management without systemd.
- The xinit session sets a normal cursor and paints the root window in the base
  colour when feh is unavailable, so a missing wallpaper tool never leaves a
  grey desktop.
- `configs/nvim/init.lua` is now an IDE: lazy.nvim bootstrap, lspconfig with
  the distro `clangd`, `pylsp`, `bashls` and `lua_ls`, nvim-cmp completion,
  treesitter highlighting, Telescope, gitsigns, Comment and which-key. No
  Mason, no Node, no Nerd Font icons.
- `verify.sh` now checks the Firefox theme, the X server in use, the XLibre
  apt source and the backports pin, and the init system, and scans the Firefox
  CSS for old palette colours.

### Changed

- `auto` now installs XLibre whenever its repository and suite are available.
  Xorg is only a fallback when the repository, key or suite is missing.
  `--xorg` skips the third-party source for a greeter, xrdp or X2Go that cannot
  start the fork; `--xlibre` fails loudly when the packages are missing.
- The init system is read from PID 1, so a machine with systemd installed but
  OpenRC booting is detected as OpenRC.
- Firmware optionals now cover iwlwifi, ipw2x00, Realtek, Atheros and Broadcom
  plus `firmware-misc-nonfree`, and Devuan gets `xlibre-archive-keyring` when
  the package exists.
- The session daemons moved out of `.xinitrc` and into `tfop-session`, inside
  the dbus session. `.xinitrc` now only prepares X.
- `pkg_installed` for apt uses the dpkg status string instead of `dpkg -s`, so a
  package in the config-files (rc) state is not treated as installed.
- The bash hook writes the real `$XDG_CONFIG_HOME` path instead of assuming
  `~/.config`, and `set_default_apps` only logs the handlers it actually set.
- The dunst config opens with `[global]`; dunst 1.12 rejects keys outside a
  section.
- The Xresources header names Darkmatter Red instead of the old theme.
- `verify.sh` also checks the dunst section, duplicate Return binding, the
  session wrapper and all three default handlers.
- The dwm-titus core, its TOML layer and `status.sh` are gone. One fixed dwm
  setup compiles keys, tags and colours from `configs/dwm/config.h`; there is no
  runtime config file to reload.
- Core build dependencies no longer include imlib2, Xrender, xcb or X11-xcb.
  The X11, Xft, Xinerama, fontconfig and harfbuzz headers remain.
- zram provider selection follows the init system: zram-generator on systemd,
  zram-tools on OpenRC and sysvinit. systemd is still never enabled from the
  installer; the drop-in is written and a reboot stays manual.
- `README.md`, `AGENTS.md` and this file describe the dwm 6.5 + slstatus core,
  the Neovim IDE, the Firefox theme and the XLibre/OpenRC paths.

### Fixed

- slstatus no longer probes a missing `BAT0` on every refresh: the battery name
  is discovered under `/sys/class/power_supply` and guarded with `access()`.
- The Wi-Fi interface name copy is bounded and the battery path format no
  longer triggers a truncation warning. Both builds compile with zero warnings.
- Optional packages still install when one candidate has no install candidate,
  and firmware names are skipped instead of poisoning the apt transaction.
- `~/.xinitrc` and the helper scripts are installed executable.
- The zram drop-in is written only after zram-generator is actually installed.

### Removed

- `vendor/dwm-titus-0.8.0` and its patch stack.
- `configs/dwm/hotkeys.toml`, `themes.toml`, `window-rules.toml` and
  `status.sh`.
- The `install_file_keep` helper that existed only for the TOML files.
- Stale i3 session handling is still present, but it now runs after the dwm, st
  and slstatus builds so a leftover i3 cannot win at boot.
