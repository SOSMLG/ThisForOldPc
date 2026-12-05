# ThisForOldPc - project instructions

One fixed, distro-agnostic dwm setup for old PCs and low-resource X11 desktops.
There are no profiles. The palette is Darkmatter Red: base `#0B0D10`, mantle
`#14171C`, surface `#1D2127`, border `#2C313A`, text `#E8E3D9`, muted `#8A8F98`,
accent `#E5484D`, deep red `#B3383D`, ember `#E8833A`.

## Entry points

- `install.sh` detects the package manager and init system, resolves one fixed
  package set (XLibre when its repository provides it, Xorg otherwise), builds
  dwm, st and slstatus from `vendor/`, sets up zram for systemd/OpenRC/sysvinit,
  deploys configs from `configs/`, and themes every Firefox profile.
- `verify.sh` is a read-only end-state check for repository files, deployed
  configs, commands and stale references. `--repo-only` checks the repository
  without host state.
- `test.sh` is the one-shot tester for a real machine: environment summary,
  verifier, runtime probes, a written report and the manual checklist. Keep it
  read-only and exit nonzero only on FAIL.

## Conventions

- Run as a normal user. Privilege escalation lives in `install.sh`:
  explicit `TFOP_PRIV`, then sudo, then doas. Do not add bare sudo calls.
- Keep `configs/` portable. No hard-coded usernames or home directories. Firefox
  profile discovery lives in `install.sh`, not in the payload files.
- XLibre is the default X server, not a second profile. On Debian and Devuan the
  installer owns the apt side: project key, deb822 source, suite check, the
  Devuan `xlibre-archive-keyring` when packaged, plus `<codename>-backports` and
  a `neovim`/`firefox-esr` pin. `auto` always resolves XLibre; Xorg is only a
  fallback when the repository, key or suite is missing. `--xorg` skips the
  third-party source and is the escape hatch for greeters, xrdp and X2Go.
  `--xlibre` forces the fork and fails when it is unavailable.
- Back up any existing config before replacing it. Compare with `cmp` first so
  unchanged files are not backed up again. Re-running the installer must be
  safe.
- Optional tools may be absent on a release; warn and continue rather than
  failing the install. This includes zram, TLP, firmware, brightnessctl, dunst,
  scrot and the browser. A known package name with no install candidate, such as
  firmware on a system without the non-free component, is skipped instead of
  poisoning the optional apt transaction.
- systemd is never driven by this repo: no `systemctl`, no unit edits. The
  zram-generator drop-in is written and a reboot stays manual. OpenRC and
  sysvinit are different: an init script and `rc-update`/`update-rc.d` are
  allowed, because that is how those systems are meant to be configured.
- Minimalism means removing waste, not compatibility. Keep xauth, xinit, xrdb,
  dbus session support, xdg-utils and Adwaita icons.
- Do not add a Nerd Font, heavy icon theme or OpenGL-only terminal. picom is
  allowed for shadows and fading only: no blur, no transparency, no corner
  radius. `TFOP_COMPOSITOR=none` must always produce a working session.
- dwm has no system tray. Volume and brightness use media keys, Wi-Fi uses
  `nmtui`. Do not reintroduce nm-applet or volumeicon.
- Daily apps stay small and replaceable: zathura, nsxiv, mpv, AbiWord/Gnumeric
  by default, LibreOffice Writer and Calc only with `TFOP_OFFICE=full`. Do not
  add an Electron app, a full LibreOffice suite, or a second file manager to the
  default set. A sound server (PulseAudio, or PipeWire when the distro ships it)
  and `xsecurelock` belong to this set so the mixer keys and session menu work.
- The session has one dbus address. `.xinitrc` prepares X only (xrdb, cursor,
  wallpaper) and runs `tfop-session` from `configs/xinit/session.sh`; that script
  starts dunst, picom, audio and slstatus and then execs dwm. Do not move a
  daemon back into `.xinitrc`, where it would land outside the bus.
- dwm keys are compile-time and unique. A second binding for the same modifier
  and keysym never fires; `verify.sh` rejects a `MODKEY+Return` zoom binding
  because Return already spawns the terminal. `super+Shift+z` is zoom.
- `vendor/` holds pinned upstream source. `vendor/dwm-6.5` is stock dwm with
  `patches/status2d-barpadding-20241018.diff` plus the small gaps change in
  `tile()` and `monocle()` that reads `gappx`; no other patch is applied. Do
  not add patches without a build and an Xvfb check. `vendor/slstatus-1.1` is
  stock slstatus; the bar layout lives in `configs/slstatus/config.h`.
  `vendor/st-luke` is Luke Smith's st fork. The build copies each tree, drops in
  the matching `configs/*/config.h`, and compiles. Keep vendored code otherwise
  unmodified.
- `/usr/local/bin/dwm` is the only supported binary. `.xinitrc` calls it through
  `/usr/local/bin/tfop-session` by absolute path so a distro package cannot
  shadow it.
- Desktop look and keys are compile-time. Change `configs/dwm/config.h` or
  `configs/slstatus/config.h` and rerun `install.sh`; there is no runtime
  config layer to keep in sync. The Firefox `user.js` and `chrome/` files are
  per-profile copies and are safe to redeploy.
- `~/.config/tfop/bashrc` is sourced, never swapped in for `~/.bashrc`. The hook
  is one guarded `[ -f ... ] && . ...` line, added once after a backup. Keep the
  shell light: no oh-my-bash, no starship. The editor uses lazy.nvim with distro
  language servers only; no Mason, no Node, no Nerd Font icons.
- Theming is static: `configs/dwm/config.h` and `configs/slstatus/config.h` for
  the bar, `configs/st/config.h` for the terminal, then Xresources, dunst, dmenu
  flags, GTK CSS, zathura, mpv, cava, fastfetch, Neovim highlights and the
  Firefox `userChrome.css` / `userContent.css`. Keep every file on the same
  palette; `verify.sh` fails on an old palette hex. No theme daemon, GTK engine,
  icon pack or wallpaper service.
