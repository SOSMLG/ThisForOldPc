![banner](assets/banner.svg)

# ThisForOldPc

installs one fixed, lightweight dwm desktop for old PCs such as ThinkCentre M58,
Centrino-era laptops and Pentium E5400 test boxes. The same setup stays usable
on stronger hardware. It uses xinit, a vendored dwm 6.5, slstatus for the bar, a
vendored st terminal, a Neovim IDE, PCManFM, a themed Firefox when available,
w3m as a tiny fallback, and picom for shadows and fading only. On Debian and
Devuan the installer adds the XLibre repository and the release backports, then
prefers XLibre with Xorg as the fallback; OpenRC and sysvinit are supported
alongside systemd.

[read the quick start](#quick-start)

| | |
| --- | --- |
| **package managers** | detects apt, dnf, pacman or zypper before installing anything. |
| **install** | `bash install.sh` runs as a normal user. Package commands escalate with sudo, or doas when sudo is absent. |
| **profiles** | one fixed setup only. There is no profile flag and no hardware-based package switching. |
| **dry run** | `bash install.sh --dry-run` prints planned package, build and config actions without changing the system. |
| **configs** | files land in `$XDG_CONFIG_HOME`, with a timestamped backup only when a file actually changes. |
| **rerun** | the script checks installed packages and skips unchanged configs, so rerunning is safe. |

## Quick start

```bash
git clone https://github.com/SOSMLG/ThisForOldPc.git
cd ThisForOldPc
bash install.sh
startx
```

Run as a normal user, not root. The installer escalates individual package
commands with sudo, or doas when sudo is absent. Set `TFOP_PRIV=doas` to force
one helper. This repo does not install a display manager, so start the session
with `startx` from a tty.

`dwm`, `st` and `slstatus` are built from source during the install, so a
compiler and the X11 development headers are required. They are part of the core
package set and are installed automatically on apt, dnf, pacman and zypper
systems. On the first `nvim` launch the plugin set is downloaded once; the
editor is usable before that and does not block on the network during install.

## Options

```bash
bash install.sh --dry-run
bash install.sh --xlibre
bash verify.sh --repo-only
bash test.sh
```

The installer accepts `--dry-run`, `--xlibre`, `--xorg`, `-h` and `--help`. The
verifier accepts only `--repo-only`, `-h` and `--help`. The tester accepts
`--repo-only`, `--log FILE`, `-h` and `--help`.

| Variable | Meaning |
| --- | --- |
| `TFOP_PRIV` | Force `sudo` or `doas` as the privilege helper. |
| `TFOP_SKIP_APT_UPDATE=1` | Skip `apt-get update` on apt systems. |
| `TFOP_XSERVER` | `auto` (default), `xlibre` or `xorg`. `auto` adds the XLibre repository on Debian/Devuan and prefers XLibre, but keeps Xorg when a display manager or remote session server (xrdp/X2Go) is installed; it falls back to Xorg when the repository or suite is missing. |
| `TFOP_BACKPORTS=0` | Do not add the release backports or the `neovim`/`firefox-esr` pin. |
| `TFOP_OFFICE` | `light` (default: AbiWord and Gnumeric), `full` (LibreOffice Writer and Calc) or `none`. |
| `TFOP_COMPOSITOR` | `auto` (default: start picom when installed), `picom` or `none`. |
| `XDG_CONFIG_HOME` | Override the config destination. |

`bash install.sh --xlibre` and `bash install.sh --xorg` are the same choice as
the environment variable. `--xorg` also leaves the XLibre repository alone,
which is the one flag that keeps a third-party source out of apt.

## What it does

- Detects `apt`, `dnf`, `pacman` or `zypper`, then installs one fixed core set:
  an X server (XLibre when its repository is available, otherwise Xorg), xinit,
  xauth, xrdb, dmenu, PCManFM, feh, Neovim, xdg-utils, xclip, w3m, a dbus
  session helper, and the compiler plus the X11, Xft, Xinerama, fontconfig and
  harfbuzz headers. xterm stays as the last-resort terminal fallback.
- Builds `dwm` from `vendor/dwm-6.5` with the status2d bar patch and a small
  gaps change in `tile()` and `monocle()` (`gappx`), `st` from
  `vendor/st-luke` (the Luke Smith fork with boxdraw, wide glyphs and clipboard
  helpers) and `slstatus` from `vendor/slstatus-1.1`. All three go to
  `/usr/local/bin`, and the session calls them by absolute path so a distro
  package cannot shadow them. There is no Quickshell, no TOML layer and no
  runtime reload: keys and colours are compiled from `configs/dwm/config.h`,
  and the bar is fed by `slstatus`.
- Resolves package names per distro. This is compatibility, not a second
  profile. Firefox is best effort because some old or 32-bit releases do not
  ship it; w3m is always installed as the fallback browser.
- Adds best-effort functional extras: NetworkManager, lxpolkit, ALSA tools,
  brightnessctl, scrot, dunst, gvfs, udisks2, mupdf, rfkill, firmware packages,
  zram and TLP. Missing extras warn and continue. Firmware names that have no
  install candidate on the enabled components are skipped instead of failing
  the whole optional transaction.
- Adds the daily app set described below: zathura for PDF, nsxiv for images,
  mpv for audio and video, archive tools, document fonts, AbiWord and Gnumeric
  (or LibreOffice Writer and Calc with `TFOP_OFFICE=full`), a terminal mixer and
  optional GUI volume, network, Bluetooth and printing helpers.
- Uses picom for shadows and fading only: no blur, no transparency, no corner
  radius. `TFOP_COMPOSITOR=none` gives a bare session. There is no system tray:
  volume and brightness work through media keys, Wi-Fi through `nmtui`.
- On Debian and Devuan it adds the XLibre apt source and `<codename>-backports`
  before resolving packages, then pins only `neovim` and `firefox-esr` to
  backports. `--xorg` skips the XLibre source and `TFOP_BACKPORTS=0` skips the
  backports.
- Writes a fresh zram-generator drop-in only when zram-generator was actually
  installed and no file already exists. On OpenRC and sysvinit it writes
  `/etc/default/zramswap` plus a small init script and enables the service. It
  never calls systemctl.
- Copies configs into `$XDG_CONFIG_HOME` (default `~/.config`) and `.xinitrc`
  into `$HOME`. Existing files are backed up only when their content differs,
  and symlinks are replaced instead of written through.
- Installs the bash setup to `~/.config/tfop/bashrc` and adds one guarded source
  line to `~/.bashrc` after backing it up. The Neovim config is one file, but it
  bootstraps lazy.nvim and the IDE plugins on first launch.

## Daily apps

dwm is the window manager, so the desktop is the app set around it. These are
picked to be small enough for a 2 GB machine and to work without a system tray:

| Task | App | Why |
| --- | --- | --- |
| PDF and EPUB | `zathura` with `zathura-pdf-poppler` | keyboard driven, light, remembers position |
| Images | `nsxiv` | maintained sxiv fork, zoom and thumbnails |
| Audio and video | `mpv` | hardware decoding, no toolkit dependency |
| Word and Excel | AbiWord + Gnumeric (`TFOP_OFFICE=light`) | opens `.doc` and `.xls`, small footprint |
| Full Office | LibreOffice Writer + Calc (`TFOP_OFFICE=full`) | real `.docx` and `.xlsx` fidelity |
| Archives | `p7zip-full`, `unzip`, `zip` | extract from PCManFM or the shell |
| Fonts | `fonts-liberation`, `fonts-dejavu-core` | Word documents stop looking wrong |
| Mixer | `pulsemixer` (`super+Shift+m`) | TUI volume, no GTK |
| Volume GUI | `pavucontrol` (`super+Shift+a`) | per-app volume when the TUI is not enough |
| Sound server | PulseAudio, or PipeWire when the distro ships it | gives the mixer and Firefox a sink on a minimal install |
| Screen lock | `xsecurelock` | small locker for the session menu |
| Visualiser | `cava` (`super+Shift+v`) | 48 bars at 30 fps, palette gradient |
| System info | `fastfetch` (`super+Shift+i`) | short summary, no logo, no Electron |
| Network | `nm-connection-editor` | Wi-Fi profiles and static addresses |
| Bluetooth | `bluez` | `bluetoothctl`; no applet |
| Printing | `cups` | manage printers at `localhost:631` |

`super+Shift+p` opens zathura. `install.sh` also makes zathura, nsxiv and mpv the
default handlers for PDF, images, audio and video through `xdg-mime`, so opening
a file in PCManFM uses them.

AbiWord is old but it starts in a second and reads `.doc`. LibreOffice is the
honest answer for `.docx` with tracked changes, so `TFOP_OFFICE=full` exists for
machines with 4 GB or more. The installer never pulls the whole suite: Writer,
Calc and the GTK3 theme only.

## Session and keys

The session starts with `startx`. `.xinitrc` loads Xresources, sets the
wallpaper with `feh --bg-fill` (or a solid base colour when feh is missing),
sets a normal cursor, then runs `/usr/local/bin/tfop-session` inside a dbus
session. `tfop-session` starts dunst, picom, the sound server and `slstatus` on
that same bus and finally execs dwm, so notifications, portals and the mixer
share one session address.

dwm keeps its appearance and keys in `configs/dwm/config.h`, which the installer
compiles into the binary. The bar text comes from `slstatus`, which writes
status2d colour codes into the root window name every two seconds: battery
(only when a battery exists), RAM, CPU, disk, Wi-Fi (only when a wireless
interface exists) and the clock. A segment with no data prints nothing instead
of `n/a`, so a desktop or a wired-only laptop stays clean. Changing a key or a
colour means rebuilding with `bash install.sh`.

`MODKEY` is the Super key. Stock dwm window management is kept, so muscle memory
from other dwm setups still works.

Common keys:

| Key | Action |
| --- | --- |
| `super+Return` | terminal (st, then stterm, then xterm) |
| `super+p` | dmenu |
| `super+Shift+Return` | browser wrapper: Firefox, Firefox ESR, then w3m |
| `super+Shift+n` | NetworkManager text UI in a terminal |
| `super+Shift+s` | screenshot to `$HOME`, when scrot is installed |
| `super+Shift+p` | zathura |
| `super+Shift+m` | pulsemixer in a terminal |
| `super+Shift+a` | pavucontrol, when installed |
| `super+Shift+v` | cava audio visualiser in a terminal |
| `super+Shift+i` | fastfetch system summary in a terminal |
| `super+Shift+x` | session menu: lock, suspend, reboot, shutdown, logout |
| `super+1` to `super+6` | view tags 1 to 6 |
| `super+Shift+1` to `super+Shift+6` | move the focused window to a tag |
| `super+j` / `super+k` | focus next / previous window |
| `super+h` / `super+l` | shrink / grow the master area |
| `super+i` / `super+d` | more / fewer windows in the master area |
| `super+Shift+z` | zoom the focused window into the master area |
| `super+t` / `super+f` / `super+m` | tile, float, monocle |
| `super+space` | cycle layouts |
| `super+Shift+space` | toggle floating for the focused window |
| `super+b` | toggle the bar |
| `super+Shift+c` | close the focused window |
| `super+Shift+q` | quit dwm |
| `XF86Audio*` | volume keys through PulseAudio/PipeWire, ALSA as the fallback |
| `XF86MonBrightness*` | brightness keys, when brightnessctl is installed |

On a 1024x600 or 1366x768 panel, monocle (`super+m`) is the practical way to
give one window the whole screen. dwm has no tabbed layout, so monocle replaces
it. Left/right stacking on such screens stays cramped unless you raise `mfact`.

If a laptop has screen tearing without a compositor, set TearFree in the
modesetting driver manually. picom is only started when it is installed, and
`TFOP_COMPOSITOR=none` keeps the session compositor-free.

## XLibre, backports and OpenRC

XLibre is a community fork of the Xorg server and a drop-in replacement at the
protocol level. On Debian and Devuan the installer adds its repository itself,
with the project key and a deb822 source, then installs `xlibre`; `auto` always
picks XLibre. Xorg is only a fallback when the repository, the key or the
matching suite is missing, so a network problem never breaks the install. A
display manager or a remote session server starts the X server itself: if
LightDM, GDM, SDDM, LXDM, XDM, xrdp or X2Go cannot start after the switch,
rerun with `--xorg`, which skips the third-party source. `--xlibre` forces the
fork and fails loudly when it is unavailable.

```text
/etc/apt/sources.list.d/xlibre-deb.sources
/etc/apt/keyrings/xlibre-deb.asc          # Debian
/usr/share/keyrings/NexusSfan.pgp         # Devuan
```

The same pass adds `<codename>-backports` when the release publishes it, plus
`/etc/apt/preferences.d/tfop-backports.pref`. The pin covers only `neovim` and
`firefox-esr`, at priority 500, so those two come from backports when a newer
build exists while the rest of the system stays on the release. Set
`TFOP_BACKPORTS=0` to skip the source and the pin.

Other apt distributions, and dnf, pacman and zypper, keep their own repositories
and resolve the X server from what is available. On Arch the package is
`xlibre-meta` from the XLibre binary repository, or `xlibre-xserver` from the
AUR.

The init system is detected, not assumed:

- **systemd**: zram uses the `zram-generator` drop-in. The installer never
  calls `systemctl`; enabling the service stays manual.
- **OpenRC**: zram uses `zram-tools`, `/etc/default/zramswap` and an OpenRC
  init script. `zramswap`, `dbus`, `elogind` and `tlp` are enabled with
  `rc-update` when their scripts exist.
- **sysvinit**: the same zram setup with a sysv init script and `update-rc.d`.
- **other**: zram and service setup are skipped with a message.

On OpenRC and sysvinit, `elogind` is installed so PCManFM, udisks2 and polkit
have a seat manager without systemd; it is skipped on systemd, where it would
conflict. No session manager or display manager is added.

## Shell and editor

The shell is deliberately plain; the editor is a small IDE. There is no
oh-my-bash, no starship, no Mason and no Node, and the install never downloads
a plugin.

- `configs/bash/bashrc` is installed to `~/.config/tfop/bashrc`. `install.sh`
  adds one guarded source line to `~/.bashrc` after backing it up, so your own
  bashrc is never replaced. It sets history, a two-line prompt with the git
  branch, and a few aliases; `~/.bashrc.local` is sourced when present.
- `configs/nvim/init.lua` bootstraps lazy.nvim on first launch, then uses the
  distro language servers (`clangd`, `pylsp`, `bashls`, `lua_ls`) when they are
  installed, with nvim-cmp completion, treesitter highlighting, Telescope fuzzy
  finding, gitsigns and Comment. A missing server is skipped quietly, and a
  plain `nvim file` loads none of the heavy plugins. No icons and no lualine,
  so it stays readable in st without a Nerd Font.

The prompt calls `git rev-parse` once per prompt and only inside a repository.
Outside git it costs a single guarded `command -v`.

## Look

The desktop uses one restrained palette, Darkmatter Red: near-black panels, warm
off-white text and a single red accent. It is a theme, not a second profile, and
it adds only picom for shadows and fading.

- `configs/wallpaper/darkmatter.png` is a generated 1920x1080 gradient with a red
  glow, faint grid and cool blue haze, set by `feh --bg-fill` at session start.
- dwm draws its own bar: tag labels on the left, window titles next, status on
  the right. The focused tag is a filled red block; titles and other tags sit on
  the base color with grey text. The bar floats 6 px below the top edge, so the
  wallpaper shows above it, while the side inset stays 0 because the status2d
  patch positions status text from the monitor width.
- Window borders are 2 px, red on the focused client and dark grey on the others,
  and `gappx` leaves an 8 px gap from the screen edge and between clients, so the
  active window is obvious.
- `configs/picom/picom.conf` adds shadows and fading only: no blur, no
  transparency, no corner radius. `TFOP_COMPOSITOR=none` keeps the session
  compositor-free.
- `configs/zathura/zathurarc` and `configs/mpv/mpv.conf` use the same palette, so
  a PDF or a video does not look like a different desktop.
- `configs/cava/config` draws the visualiser with a deep red to ember gradient on
  the base color, and `configs/fastfetch/config.jsonc` prints a short system
  summary in the same colors. The session menu in `configs/dwm/power.sh` uses the
  same dmenu flags as the launcher.
- `slstatus` feeds the bar through the status2d renderer compiled into dwm:
  grey labels, off-white values, red when the battery is low, and a segment
  disappears when the hardware or sensor is absent.
- `configs/st/config.h` builds a terminal with the same 16-color palette, red
  cursor and no blink, so the terminal does not fight the desktop.
- `configs/X11/Xresources` sets the matching colors for any X toolkit that still
  reads resources, and keeps a readable DejaVu Sans Mono face.
- `configs/dunst/dunstrc` matches the bar: dark body, red frame, wrapped text and
  no transparency.
- `configs/gtk-3.0/gtk.css` themes GTK3 apps such as PCManFM and file dialogs:
  headerbars, buttons, entries, menus, selection, tooltips and scrollbars.
- `configs/firefox/user.js` and `configs/firefox/chrome/*.css` theme the Firefox
  toolbar, tabs, menus, about: pages and scrollbars. The installer writes them
  into every profile; a fresh home gets a default profile so the first launch is
  already dark.
- `configs/nvim/init.lua` sets matching Neovim highlight groups with 256-color
  values, so it looks right even without truecolor.

Every item is a static file, or a variable compiled into dwm and st. There is no
theme daemon, GTK engine, icon pack or wallpaper service. picom is the only
extra process for the look, and `TFOP_COMPOSITOR=none` removes it. The bar is a
single `slstatus` process; there is no panel and no tray.

## Hardware notes

- 2 GB RAM is the realistic floor for Firefox with one or two tabs.
- 1 GB RAM is text-browser territory. Use w3m and keep the tab count low.
- For 32-bit or very old machines, antiX or MX Linux is a better base distro.
  The window manager is rarely the bottleneck at that point.
- The Pentium E5400 test box should use the same installer. TLP is less useful
  on a desktop because there is no battery.

## zram

On systemd, when zram-generator is available, the installer writes a fresh
`/etc/systemd/zram-generator.conf.d/tfop.conf` containing:

```ini
[zram0]
zram-size = ram / 2
compression-algorithm = lz4
```

That means about 1 GB of zram on a 2 GB Pentium E5400 box. lz4 is cheaper on
weak CPUs than zstd. No backing device is set, so zram does not hit a slow HDD.

On OpenRC and sysvinit the installer uses `zram-tools` instead: it writes
`/etc/default/zramswap` with `PERCENTAGE=50`, `ALGO=lz4` and `PRIORITY=100`,
installs a small init script, enables `zramswap` with `rc-update` or
`update-rc.d`, and tries to start it. systemd is never enabled from here: the
drop-in is written and a reboot is left to you. If zswap is active, zram may
stay unused; check your distro docs before enabling both. Do not hibernate to
zram swap.

## Verification

```bash
bash verify.sh
bash verify.sh --repo-only
bash test.sh
```

The shell checks are read-only. Normal mode checks deployed configs, required
commands, optional commands and stale references. It exits nonzero for missing
required files or commands. `--repo-only` checks repository files only, so it is
safe in clean CI where nothing is installed.

`test.sh` is the one-shot tester for a real machine. It prints the distro,
kernel, init system and X server, runs the verifier, adds runtime probes for
Neovim, dunst, cava, mpv, zathura, picom and fastfetch, writes
`tfop-report-<date>.txt`, and ends with the manual checklist that needs a screen
and a keyboard. It exits 0 only when the verifier passes with no FAIL lines.

The verifier also reports the X server in use (XLibre or Xorg), whether the
XLibre apt source and the backports pin exist, the init system, and whether each
Firefox profile carries the theme. A build is the real
check for `config.h`, and `bash install.sh --dry-run` prints the build and
deployment plan without touching the system.

## Layout

```
install.sh                          main installer
verify.sh                           read-only end-state verifier
test.sh                             one-shot tester and report
vendor/dwm-6.5/                     pinned dwm source + status2d patch
vendor/slstatus-1.1/                pinned slstatus source
vendor/st-luke/                     pinned st source
configs/dwm/config.h                dwm fonts, tags, layouts, MODKEY (build input)
configs/slstatus/config.h           bar segments and status2d colours (build input)
configs/dwm/browser.sh              Firefox/ESR/w3m browser wrapper
configs/dwm/audio.sh                PipeWire/PulseAudio/ALSA volume wrapper
configs/dwm/power.sh                dmenu session menu
configs/dwm/term.sh                 terminal picker installed as tfop-term
configs/st/config.h                 st font, colors and keys (build input)
configs/firefox/user.js             Firefox dark defaults
configs/firefox/chrome/             userChrome.css and userContent.css
configs/wallpaper/darkmatter.png    lightweight wallpaper
configs/xinit/xinitrc               xinit session
configs/xinit/session.sh            session daemons + dwm, installed as tfop-session
configs/X11/Xresources              X colors and font
configs/dunst/dunstrc               notification styling
configs/nvim/init.lua               Neovim IDE config
configs/bash/bashrc                 bash prompt, history and aliases
configs/gtk-3.0/settings.ini        GTK dark settings
configs/gtk-3.0/gtk.css             GTK3 app theme
configs/zram/zram-generator.conf    zram drop-in (systemd)
configs/init/zramswap.*             OpenRC/sysvinit zram script and defaults
configs/picom/picom.conf            compositor: shadows and fading
configs/zathura/zathurarc           PDF viewer colors
configs/mpv/mpv.conf                video player colors and fast profile
configs/cava/config                 audio visualiser colors
configs/fastfetch/config.jsonc      system summary layout
AGENTS.md                           project conventions
```

## License

MIT. See [LICENSE](LICENSE).

## Related repos

- [DebianSway](https://github.com/SOSMLG/DebianSway): Sway on Debian/Devuan.
- [DevuanSway](https://github.com/SOSMLG/DevuanSway): Sway on Devuan with OpenRC.
- [DevuanDwm](https://github.com/SOSMLG/DevuanDwm): minimal dwm desktop for Devuan.
- [Devuan-Kde](https://github.com/SOSMLG/Devuan-Kde): KDE Plasma on Devuan.
- [XfceMlg](https://github.com/SOSMLG/XfceMlg): XFCE desktop toolkit.
- [Omaxian OS](https://github.com/aozora/omaxian-os): XLibre, non-systemd and
  light-desktop ideas borrowed here, not code.

## Repository standard

This repo follows the SOSMLG standard: [contributing](CONTRIBUTING.md), [security](SECURITY.md), [changelog](CHANGELOG.md). Local workflow: [English guide](https://github.com/SOSMLG/.github/blob/main/docs/GIT_GUIDE.md) / [Arabic guide](https://github.com/SOSMLG/.github/blob/main/docs/GIT_GUIDE.ar.md). Visual standard: [theme](https://github.com/SOSMLG/.github/blob/main/docs/THEME.md) / [???????????? ????????????](https://github.com/SOSMLG/.github/blob/main/docs/THEME.ar.md).
