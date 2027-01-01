# ry-crostini

**9.0.3** · 1 January 2027 · [Changes and errata](CHANGELOG.md) · [MIT](LICENSE)

Set up command-line tools, development headers, desktop utilities and game
launchers in an ARM64 Debian Linux environment on ChromeOS (Crostini container
or M147+ Baguette VM). The reference device is a Lenovo IdeaPad Duet 5
Chromebook, 13Q7C6. The hardware profile is a Snapdragon 7c Gen 2, 4 GB of RAM
and 128 GB of storage. [Lenovo lists several configurations](https://psref.lenovo.com/syspool/Sys/PDF/IdeaPad/IP_Duet_5_Chromebook_13Q7C6/IP_Duet_5_Chromebook_13Q7C6_Spec.html).
The installer checks the environment architecture, OS and ChromeOS indicators.
It cannot identify the retail SKU or guarantee graphics acceleration (ChromeOS
M147+ marks Linux graphics acceleration unsupported; see
[ChromeOS app development news](https://developers.google.com/chromeos/app-development/develop/news)).

[Start](#start) · [Existing installations](#existing-installations) ·
[Options](#options) · [Steps](#steps) · [File inventory](#file-inventory) ·
[Gaming](#gaming) · [Verification](#verification) · [Recovery](#recovery) ·
[Tests](#tests)

## Start

1. Open **Settings → About ChromeOS → Developers**. Set up the
   [Linux development environment](https://support.google.com/chromebook/answer/9145439?hl=en).
   Device policy can restrict availability.
2. [Back up Linux](https://support.google.com/chromebook/answer/9592813?hl=en).
   Save the backup outside the container. Close games and save any open work.
3. Extract the release into Linux files. Start Terminal in the extracted project
   directory. Use your normal account. The examples use fish-compatible command
   lines. The installer and its launchers require Bash 5 or newer.
4. Check the environment before installing.

```fish
uname -m
dpkg --print-architecture
grep -E '^(ID|VERSION_CODENAME)=' /etc/os-release
df --human-readable /
bash ry-crostini.sh --version
bash ry-crostini.sh --help
```

Expect `aarch64`, `arm64`, `debian` and either `bookworm` or `trixie`.
The installer needs a writable local home owned by you, the default `~/.config` layout,
GNU utilities, `flock`, APT, sudo and working repositories. `/dev/.cros_milestone`,
`/opt/google/cros-containers/etc/lsb-release` or `/mnt/chromeos` is used as a
ChromeOS compatibility check. Use the normal ChromeOS Terminal with a running
user session for desktop checks. Setup and full verification stop on a custom
`XDG_CONFIG_HOME`. Check the actual location of your settings before proceeding.
A symlinked home directory or linked parent of a managed target is unsupported.

| Requirement | Reason |
|---|---|
| At least 5 GiB free on `/` for steps 1–2 | A clean Trixie package set and its downloaded archives can exceed 4 GiB together. Allow more space for upgrades and games. |
| At least 2 GiB for resumes at steps 3–10 | This is a lower bound for partially provisioned systems. The remaining workload varies. |
| Prefer at least 10 GiB free | The installer warns below this level. The checks cannot predict space needed by every package script. |

**Installation changes the environment.** Step 2 upgrades eligible packages on
the current release. Later steps install software, create settings and may start
audio sockets. APT may run package-maintainer scripts and start services. Inspect
the [file inventory](#file-inventory) first. For an existing setup, complete
the [migration review](#existing-installations) before proceeding.

```fish
# DANGER — upgrades installed packages and provisions the current environment.
bash ry-crostini.sh
```

To check an existing setup without installing packages, use the following command.
An unprovisioned environment will report missing requirements.

```fish
bash ry-crostini.sh --verify
```

After setup, save work, shut down Linux from the Terminal shelf menu and reopen
Terminal to pick up new session settings. Verify again in that session.

## Existing installations

Version 9 keeps the current Debian release. The old `--upgrade-trixie` switch
now prints guidance and exits 2 before modifying anything. ChromeOS M147+
defaults new Linux setups to Debian 13 (Trixie) in Baguette and has deprecated
UI-based Debian upgrades ([ChromeOS app development news](https://developers.google.com/chromeos/app-development/develop/news)).
Debian 12 (Bookworm) is in [Debian LTS](https://wiki.debian.org/LTS/Bookworm)
through 30 June 2028, which excludes `games` section packages (`dosbox`,
`scummvm`, `retroarch`). Moving from Bookworm to Trixie typically means backing
up Linux files and recreating the Linux environment on M147+, or planning a
manual migration with the
[Debian 13 upgrade notes](https://www.debian.org/releases/trixie/release-notes/upgrading.en.html).
Avoid replacing suite names across vendor sources.

**From 9.0.0–9.0.2 or 8.x** — Plain numbers in `~/.ry-crostini-checkpoint`
(9.0.0 and 8.x) cannot identify the installer version, Debian release or tuning
choice; a default run honors them with a warning. Version-tagged checkpoints
from 9.0.1–9.0.2 stop automatic resume. Start at step 1 to apply the revised
setup and refresh older managed launchers after reviewing the changes.

Review these additional items if an 8.x release ran, even if it stopped early.

| Check | Action |
|---|---|
| `/etc/apt/apt.conf.d/90parallel` | Active `--force-unsafe-io` or `--force-all` in APT configuration blocks installation. Back up the file and remove any unsafe force option from that legacy file. Review other APT configuration files if the option remains active. |
| `bookworm-backports` and `bookworm-backports-sloppy` | [Debian ended updates on 9 August 2026](https://backports.debian.org/Instructions/). Disable obsolete entries in the relevant `.list` or `.sources` stanzas after review. Preserve ordinary Debian, security and ChromeOS entries. |
| Source backups | Compare `/etc/apt/*.pre-trixie`, `/etc/apt/cros.list.pre-modernize` and `/etc/apt/cros.list.regenerated` with active entries, when present. Verify vendor suite names separately. |
| `ry-crostini-cros-pin.service` | Older versions could move `cros.list` at boot. Inspect the unit and compare guest source files and backups before retiring it. Duplicate filenames alone do not establish equivalent content. |
| Holds, maintenance timers and service masks | Check which settings were intentional. Review `cros-guest-tools`, PulseAudio, earlyoom, man-db and maintenance timers separately. The script leaves existing holds and masks in place. |
| Other 8.x changes | Check `/etc/systemd/system/tmp.mount.d/override.conf`, `/etc/default/earlyoom`, `/etc/locale.gen`, `~/.config/environment.d/sommelier.conf` (from pre-8.2.0 runs), the man-db auto-update policy and membership of `input`. Preserve administrator policy. |
| Old logs and audio settings | Earlier `~/ry-crostini-*.log` files are outside current rotation. Inspect old PipeWire and WirePlumber rules when changing audio stacks. The installer preserves rules for stacks it skips. |

Use read-only checks first. Avoid sharing raw repository URLs or logs containing
private paths, tokens or host names.

```fish
apt-mark showhold
apt-cache policy
apt-config dump | grep -Ei 'dpkg::options.*force.*(unsafe-io|all)'
dpkg --audit
systemctl cat ry-crostini-cros-pin.service
systemctl is-enabled apt-daily.timer apt-daily-upgrade.timer fstrim.timer e2scrub_all.timer man-db.timer
systemctl --user is-enabled pulseaudio.service pulseaudio.socket pipewire.socket pipewire-pulse.socket
systemctl is-enabled earlyoom.service
id --groups --name
```

A missing legacy unit or an empty search result can be normal. When the
configuration is ready, start a complete run.

```fish
# DANGER — restarts provisioning at step 1 and updates eligible packages.
bash ry-crostini.sh --from-step=1
```

## Options

| Invocation or flag | Behavior |
|---|---|
| No flags | Resume the last install checkpoint. Start at step 1 if none exists. Step 10 or a higher legacy checkpoint repeats verification and clears progress on success. Sudo may prompt for setup. |
| `--interactive` | Offer optional ChromeOS guidance and a help link in step 1. With an explicit start, use only `--from-step=1`. Share only folders or permissions you need. |
| `--from-step=N` | Start at N and run through step 13. Starting at 3–10 refreshes indexes and checks the release without repeating the general upgrade. |
| `--verify` or `--from-step=11` | Run all checks. Write a new log and keep install progress. No sudo, package actions, service restarts or environment imports. |
| `--from-step=12` | Check only launchers and soundfont, then summarize. |
| `--from-step=13` | Report no checks and exit 3. |
| `--reset` | Prompt to remove only the checkpoint. `--force` skips confirmation and is required without a terminal on standard input. Both honor the run lock. |
| `--help` or `--version` | Print information and exit without creating state. |
| `--` | End options. Positional arguments are rejected. |

`--verify` and `--from-step` are mutually exclusive. Use `--force` only with
`--reset`. A forced start at steps 1–10 changes the resume point. Check the
supplied number before skipping prerequisites.

| Status | Interpretation |
|---|---|
| 0 | Requested action succeeded or reset was cancelled. Checks may include warnings. Check the scope and totals. |
| 1 | Setup guard, operation or verification failed. External command failures can also propagate their status. |
| 2 | Usage error or retired release upgrade. |
| 3 | No verification checks ran. |
| 129, 130, 131, 143 | HUP, INT, QUIT or TERM reached the installer's signal handler. |

### Resource options

By default, the installer preserves the system locale and leaves maintenance
timers alone. It does not install earlyoom by default. To request earlyoom,
volatile journal storage and a parallel make default of up to four jobs, use
`env RY_TUNE_RESOURCES=1` before the installer invocation. Repeat it on resumes
and checks. **This can terminate applications under memory pressure and discard
new journal history at shutdown.** Use the default profile if you need persistent
diagnostics. Omitting the option later leaves an installed earlyoom service
in its existing state; step 9 retires the managed journal override and drops
`MAKEFLAGS` from `~/.config/environment.d/60-ry-crostini.conf`.

## Steps

| Step | Work |
|---|---|
| 1 | Check the system, disk and package state. Inspect graphics, capture devices, Sommelier and connectivity. |
| 2 | Require a successful APT refresh, matching trusted Debian main ARM64 index and consistent package state. Upgrade with removals prohibited. Held packages can remain behind. |
| 3 | Install CLI tools, including Git, curl, jq, tmux, ripgrep, fd-find and bat. Add shortcuts where the names are free. |
| 4 | Install compilers, CMake, pkgconf and development headers. |
| 5 | Install Mesa, Wayland, X11, portal and Vulkan tools. Leave driver and platform selection to the session. |
| 6 | Keep PulseAudio or a configured server when detected. Otherwise request `pipewire-audio`. Preserve installed standard FFmpeg codecs. Apply supported audio settings only. |
| 7 | Set GTK, Qt, cursor, font and X11 preferences. Merge managed X resources when an X display is available. |
| 8 | Add xterm, desktop session integration (`dbus-user-session`), fonts and GNOME Disks. Refresh the font cache. |
| 9 | Initialize missing XDG settings, write user-service defaults and handle opted-in resource policy. |
| 10 | Install game tools, seed missing application settings and write three launchers. Recheck package health. |
| 11 | Check native and architecture-independent packages, executable paths, configuration files and available session features. |
| 12 | Check the GM soundfont and compare launcher contents and syntax without running the installed launchers. |
| 13 | Show totals, log path and elapsed time. A successful full install clears the checkpoint. |

Package changes use `--no-remove`. After step 2, [APT install requests](https://manpages.debian.org/trixie/apt/apt-get.8.en.html)
use `--no-upgrade` to skip upgrades of explicitly named installed packages.
Dependency changes can still be required. The script refuses changes to held
packages, downgrades and unauthenticated installs through APT options.
Qt/GTK platform theme extras (step 7) and extra FFmpeg codecs (step 6) are
optional; a standard FFmpeg codec library already installed takes precedence.
A failed required package request keeps the checkpoint at the previous
successful step and fails the final result. The installer can try remaining
packages while dpkg and APT dependencies remain consistent. APT trust and
origin checks do not validate every third-party package. Review enabled sources
before installation. Local trust overrides and administrator hooks still apply.
The installer checks APT for unsafe dpkg force options and requests safe unpack
I/O for its own package transactions.

Step 6 looks for native `pulseaudio` or `cros-pulse-config`, `PULSE_SERVER` and
an explicit [default-server](https://manpages.debian.org/trixie/pulseaudio/pulse-client.conf.5.en.html)
in PulseAudio client settings. This is a conservative file check. It cannot
resolve every include, override or session-specific server. Use `pactl info`
to confirm which server answers. Connecting can start a server on demand.

## File inventory

The installer identifies its own `ry-crostini:X.Y.Z` notices in the opening
comments within the first eight lines. Game preferences are always first-use
files, even when marked. Back up personal edits before updating a managed file.
The writer preserves unmarked files and backs up changed managed files beside
the original as `.bak.XXXXXXXX` with a random suffix. Identical contents and
permissions skip replacement. User preferences are written with mode 0600,
launchers with 0700 and system drop-ins with 0644. The managed writer rejects
unsafe destinations, including linked parents. If you keep dotfiles in a
symlinked tree, review the paths before running.

| Location | Behavior |
|---|---|
| `~/.ry-crostini/` | Private directory, mode 0700. An advisory lock guards setup, verification and reset for this user. |
| `~/.ry-crostini/ry-crostini-*.log` | New private log per setup or verification run, mode 0600. Install runs rotate matching logs older than seven days. |
| `~/.ry-crostini-checkpoint` | An atomic record holds the completed step, installer version, Debian codename and tuning flag. Explicit verification keeps it unchanged. |
| `/usr/local/bin/fd` and `/usr/local/bin/bat` | Optional links to `/usr/bin/fdfind` and `/usr/bin/batcat`. Existing paths are left alone. |
| `/etc/profile.d/ry-crostini-env.sh` | A recognized older global profile is backed up and retired to comments. |
| `/etc/systemd/journald.conf.d/volatile.conf` | Optional volatile policy. Without opt-in a previously managed override is retired to comments. |
| `~/.config/environment.d/` | `gpu.conf` sets a default Mesa shader cache limit where supported without overriding an existing setting. `qt.conf` supplies a GTK platform theme default. `60-ry-crostini.conf` supplies editor, pager and opted-in parallel make defaults. |
| `~/.config/pipewire/{pipewire,pipewire-pulse}.conf.d/10-ry-crostini-gaming.conf` | PipeWire and pipewire-pulse 1.4 or later on the selected PipeWire path. A 512-frame quantum at 48 kHz spans 10.67 ms. End-to-end latency varies. |
| `~/.config/wireplumber/wireplumber.conf.d/51-crostini-alsa.conf` | Playback rules require the above audio path and WirePlumber 0.5 or later. |
| `~/.config/gtk-3.0/settings.ini`, `~/.config/gtk-4.0/settings.ini` and `~/.gtkrc-2.0` | Theme, font and cursor preferences. GTK 3 and GTK 2 request dark Adwaita and grayscale Xft hints; GTK 4 omits `gtk-application-prefer-dark-theme` (to avoid libadwaita warnings) and follows Fontconfig on GTK 4.16+. Individual applications may override them. |
| `~/.Xresources`, `~/.config/fontconfig/fonts.conf` and `~/.icons/default/index.theme` | Logical Xft DPI of 96, grayscale font rendering and Adwaita cursor. Step 7 merges `~/.Xresources` into the active X display; Crostini's `sommelier-x` resets `Xft.dpi` on restart and does not auto-load `~/.Xresources` unless merged from `~/.sommelierrc`. |
| `~/.config/user-dirs.dirs` and `~/.config/user-dirs.locale` | The XDG utility can initialize missing settings and standard directories. |
| `~/.cache`, `~/.local/share` and `~/.local/share/applications` | Created as needed for cache and desktop data. |
| `~/.config/retroarch/retroarch.cfg` and `~/.config/scummvm/scummvm.ini` | First-use defaults only. Existing files and ScummVM game entries are preserved. |
| `~/.config/dosbox-x/dosbox-x.conf` and `~/.box64rc` | First-use Trixie defaults. The Box64 file is created only with Box64 available. |
| `~/.local/bin/` | `run-game`, `run-x86` and `gog-extract`. Use the full paths below if this directory is outside your PATH. |

The inventory covers direct installer actions. APT, XDG, desktop tools and
games also maintain their own files. [environment.d](https://manpages.debian.org/trixie/systemd/environment.d.5.en.html)
affects processes launched through the user service manager. Other launch
paths, including new terminal shells, can supply a different environment.

## Gaming

| Component | Debian 12 Bookworm | Debian 13 Trixie |
|---|---|---|
| DOS | `dosbox` | `dosbox-x` |
| Retro and adventure games | RetroArch, assets, ScummVM and FluidSynth GM soundfont | Same |
| x86 Linux | `qemu-user` | `qemu-user` and optional `box64` |
| Extraction | Python 3, innoextract and unar | Same |
| 7-Zip | `p7zip-full` | `7zip` |

Both paths try `unrar` only if APT offers a candidate. The installer leaves
repository components unchanged. QEMU is requested without recommendations.
The [Trixie Box64 package](https://packages.debian.org/trixie/arm64/box64/filelist)
includes a binfmt rule. Automatic handling of x86-64 programs depends on
container support and local policy.

### Launch games

```fish
~/.local/bin/run-game --help
~/.local/bin/run-game retroarch
~/.local/bin/run-game scummvm
~/.local/bin/run-x86 --help
```

`run-game` looks up bare executable names in `PATH` and then in `/usr/games`,
where Debian installs [ScummVM](https://packages.debian.org/trixie/arm64/scummvm/filelist).
Explicit paths are honored, and unknown leading options exit 2 (use `--` before
a command starting with `-`). The launcher tries optional scheduling and I/O
priority hints. CPU affinity requires different reported CPU capacities and at
least two permitted CPUs above the minimum capacity, preferring the highest
capacity tier when at least two exist. Set `RY_GAME_AFFINITY=0` to let the
scheduler choose. The default malloc arena limit is two unless already set, and
`MESA_GLTHREAD` is forwarded to `mesa_glthread` when set.

`run-x86` reads the ELF header of a supplied file. Little-endian x86-64 uses
Box64 when available, otherwise `qemu-x86_64`. i386 uses `qemu-i386`. Set
`env BOX64_DYNAREC_CALLRET=0` before `run-x86` if a title is unstable under
Box64's call/return optimization. An emulator failure is returned directly.
Dynamic executables may need matching guest loaders and libraries. This does
not install Wine or run Windows PE files. Use only trusted software. Emulation
does not isolate a process from your data.

### Emulator preferences

- RetroArch defaults request the `gl` renderer and PulseAudio-compatible output.
  A 32 ms latency request is a preference. Save-on-exit is off in the seeded
  configuration. Back up settings before editing them.
- A libretro core is required for each system. [Downloader availability varies by build](https://docs.libretro.com/guides/download-cores/).
  Check the Debian options below. Start with shaders off and test timing on the
  actual device before enabling extra latency or shader features.
- ScummVM stores game entries in its [configuration file](https://docs.scummvm.org/en/latest/advanced_topics/configuration_file.html).
  Keep a copy when migrating. The installer will not replace it.
- Existing `~/.retroarch.cfg` and `~/.scummvmrc` files can supply older settings.
  Setup avoids introducing a competing default. Check both locations if the
  application loads an unexpected library.
- DOSBox-X uses automatic CPU selection. For 8.x samples (8.1.29–8.2.0), move `aspect`
  and any `glshader` setting from `[sdl]` to `[render]`. If only a versioned
  `~/.config/dosbox-x/dosbox-x-*.conf` exists, setup leaves it in place.
  Confirm which file is active or select a trusted file explicitly with
  [the -conf option](https://manpages.debian.org/trixie/dosbox-x/dosbox-x.1.en.html).

```fish
apt-cache search '^libretro-'
apt-cache policy libretro-mgba retroarch scummvm dosbox dosbox-x box64 qemu-user
```

### Extract a trusted GOG download

```fish
~/.local/bin/gog-extract --help
~/.local/bin/gog-extract ./setup_game.exe ~/Games/Example
~/.local/bin/gog-extract ./game.sh ~/Games/ExampleLinux
```

Use a new directory on the Linux filesystem for each extraction. Keep matching
`.bin` files beside the installer. [innoextract](https://manpages.debian.org/trixie/innoextract/innoextract.1.en.html)
handles supported Windows Inno Setup installers. An incomplete directory scan,
links or special files in the Windows output prevent publication. For a Linux `.sh` file, the
helper reads only regular files under `data/` in a compatible ZIP payload.
It checks extracted lengths, skips links and special files and ignores the shell prefix. Other formats
can fail. Omitted links may need review. The output filesystem must support
atomic no-replace renames, which the helper verifies before unpacking (shared
`/mnt/chromeos/` 9p mounts do not support it). Extracting files does not
guarantee they will run on ARM64.

## Verification

```fish
bash ry-crostini.sh --verify
glxinfo -B
vulkaninfo --summary
pactl info
systemctl --user list-units 'sommelier*.service' 'pipewire*' 'wireplumber*'
fc-match sans-serif
```

| Observation | Interpretation and next check |
|---|---|
| `FAIL` | Identify the missing package, file or failing operation in the log. Fix the cause, then rerun setup from the affected step. |
| `WARN` | Check optional availability or session state. Review custom launchers before use. |
| Missing `*-security` APT index | Default Baguette images can omit `trixie-security`. Review `/etc/apt/sources.list` and `/etc/apt/sources.list.d/` so Debian security updates are enabled. |
| `llvmpipe` or a Vulkan CPU device | The reported renderer uses software. A render node alone cannot prove hardware acceleration, and ChromeOS M147+ marks Linux graphics acceleration unsupported. Test the target application. |
| No display or Sommelier service | Start a ChromeOS Terminal session and check the user units again. No experimental flag is required by this script. |
| Xft DPI differs after restart | Crostini's `sommelier-x` sets `Xft.dpi` on startup and does not auto-load `~/.Xresources`. Merge with `xrdb -nocpp -merge ~/.Xresources` (or from `~/.sommelierrc`) if you want a fixed 96 DPI. |
| No sound or idle PipeWire | Socket-activated PipeWire units start when an audio client connects. Run `pactl info` manually, check user sockets/services and test playback. A capture node cannot prove microphone permission. |
| Stock Bookworm audio | Older PipeWire and WirePlumber versions skip incompatible drop-ins. [WirePlumber changed its configuration model in 0.5](https://pipewire.pages.freedesktop.org/wireplumber/daemon/configuration/migration.html). |

Verification reads package status and tests launcher syntax and contents.
An altered launcher claiming the current version fails verification. An older
or custom launcher with acceptable permissions (and valid Bash syntax when it
uses a Bash shebang) receives a warning.
Inspect custom launchers before use. A matching marker alone cannot prove
that the contents are correct.
It cannot certify game compatibility, permission grants, audio latency or
device performance. Optional microphone access, USB, folder sharing and port
forwarding depend on ChromeOS and administrator policy. Share only what you
need. Linux apps share the same container permissions.

## Recovery

- **Interrupted install.** Check `dpkg --audit` and `apt-cache policy`. Resolve
  package issues before resuming. A checkpoint at 10 repeats verification.
  To reinstall missing software, choose the corresponding earlier step.
- **Different profile.** New checkpoints require a matching installer version,
  Debian release and `RY_TUNE_RESOURCES` value. Restore the original profile
  to resume or review the changes and explicitly start at step 1.
- **Busy lock.** Wait for the other process. Keep `~/.ry-crostini/` in place.
  If the old `~/.ry-crostini.lock` exists, check for a running 8.x instance
  before moving a stale lock directory aside.
- **Changed settings.** Compare the saved `.bak.` sibling with the current file.
  Restore selected settings from a verified copy. A managed marker allows
  replacement during later setup runs. Remove it from a file you intend to own.
- **Full rollback.** Reset only clears progress. It does not uninstall software,
  restore timer policy or undo package upgrades. ChromeOS restore replaces
  current Linux files and apps. Save newer data separately first and check
  architecture compatibility in the [restore guide](https://support.google.com/chromebook/answer/9592813?hl=en).

## Tests

Run static and CLI checks from the project directory as a normal user with
Bash 5. ShellCheck is optional for local linting. On a provisioned ARM64
ChromeOS Linux environment, run `--verify` for non-destructive checks.

```fish
bash -n ry-crostini.sh
shellcheck -x -s bash -S style ry-crostini.sh
bash ry-crostini.sh --version
bash ry-crostini.sh --help
```

[Project repository](https://github.com/ryanmusante/ry-crostini) · [MIT license](LICENSE) · Copyright © 2026–2027 Ryan Musante
