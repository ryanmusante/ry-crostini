Changes for ry-crostini
=======================

Newest first. Versioning is MAJOR.MINOR.PATCH. Line references below
describe the version named in each entry.


9.0.3 - 2027-01-01
------------------

  - Replace obsolete dbus-x11 with dbus-user-session in GUI_PKGS, remove
    archived and unused adwaita-qt/adwaita-qt6 from THEME_OPTIONAL_PKGS, and
    switch THEME_PKGS from the fonts-noto metapackage to fonts-noto-core to
    avoid pulling unused extra Noto font families alongside explicit GUI_PKGS
    font selections.
  - Split GTK 3 and GTK 4 templates so gtk-4.0/settings.ini omits
    gtk-application-prefer-dark-theme (avoiding libadwaita runtime warnings)
    and relies on Fontconfig on GTK 4.16+; update fonts.conf DOCTYPE to
    urn:fontconfig:fonts.dtd and scope GTK 3 INI checks to [Settings].
  - Unify APT --force-unsafe-io / --force-all inspection between
    _apt_preflight and read-only _verify_configuration via a shared
    _apt_has_unsafe_dpkg_options helper over apt-config dump, covering scalar
    and list keys, Binary::apt(-get):: scopes, #clear, named list items and
    non-90parallel APT config files.
  - Support ChromeOS M147+ Baguette milestone detection via
    /opt/google/cros-containers/etc/lsb-release alongside
    /dev/.cros_milestone, and warn during APT refresh and verification when
    the Debian <suite>-security main arm64 index is missing.
  - Defer persisting --from-step=N checkpoints until after _apt_preflight
    succeeds so failed preflight checks never clobber an earlier checkpoint.
  - Add unknown-option rejection (-* exits 2) and MALLOC_ARENA_MAX /
    MESA_GLTHREAD documentation to run-game; bound Linux ZIP stream
    decompression in gog-extract to declared entry sizes in 1 MiB chunks;
    accept #!/bin/bash shebangs on older managed launchers and reject NUL
    bytes in managed or script launchers in _verify_wrapper.
  - Detect misplaced aspect or glshader entries inside [sdl] (including
    headers with inline comments) directly when checking preserved DOSBox-X
    configs, and check deb822 bookworm-backports.sources alongside
    bookworm-backports.list.
  - Reconcile post-restart verification for Crostini sommelier-x Xft DPI and
    socket-activated PipeWire/WirePlumber units; deduplicate DRM render-node
    discovery and _probe timeout calls; prune orphaned .log.strip_* tempfiles
    during log rotation; clean up normal-path tempfiles directly in
    _write_file_impl; and tighten cleanup/color/timeout/redirection hygiene.
  - Update --help alignment, Step 8 banner, --upgrade-trixie guidance,
    LICENSE copyright years (2026-2027) and README.md for ChromeOS M147+
    Baguette, deprecated UI Debian upgrades, unsupported graphics
    acceleration, and Debian 12 Bookworm LTS scope.


9.0.2 - 2026-12-31
------------------

  - Fix POSIX sh/dash compatibility on the Bash 5 version guard and tighten
    the sourcing and stdin execution guard so piped or stdin invocations exit
    with status 2 instead of falling through past a failed return.
  - Reject trailing slashes and dot/dotdot segments in HOME to close the
    lstat symlink-dereference bypass, and normalize trailing slashes on
    XDG_CONFIG_HOME comparisons.
  - Preserve terminal cursor position across DECSTBM scroll-region setup and
    SIGWINCH resizes, disable the progress bar under CI, clamp progress
    steps, clear the bar on narrow/short terminals, and broaden ANSI log
    stripping for charset-select and colon-delimited SGR sequences.
  - Trap HUP/INT/QUIT/TERM inside _save_checkpoint and _write_file_impl
    subshells with sudo -n cleanup guards so interrupted writes never leak
    staging tempfiles or incomplete .bak backups; close lock FD 9 and stdin
    in child helpers.
  - Align Step 9 retirement checks for /etc/profile.d/ry-crostini-env.sh and
    /etc/systemd/journald.conf.d/volatile.conf with _managed_header so older
    8.x headers retire reliably, and read headers SIGPIPE-free and NUL-safe.
  - Preserve user MESA_SHADER_CACHE_MAX_SIZE overrides in environment.d
    gpu.conf, drop trailing blank line in 60-ry-crostini.conf when
    RY_TUNE_RESOURCES=0, and harden unattended APT calls with
    --force-confdef, Acquire::Retries=3, APT_LISTCHANGES_FRONTEND=none,
    NEEDRESTART_MODE=l and explicit suite diagnostics.
  - Harden _verify_wrapper against setuid/setgid/sticky bits, unsafe
    ~/.local or ~/.local/bin permissions, stat -L and cmp --bytes TOCTOU
    blind spots, off-line-2 current-version header spoofs, and false failures
    on preserved custom non-Bash launchers.
  - Harden embedded launchers: reject unknown leading options in run-x86 and
    gog-extract, normalize gog-extract paths with os.path.abspath before
    lexists/mkdir, preflight renameat2(RENAME_NOREPLACE) before unpacking,
    clean up created parent directories on failure, preserve 128+signum exit
    codes on HUP/TERM, support tri-cluster CPU affinity and partial
    RLIMIT_NICE boosts in run-game, and replace sed with literal bash
    substitution in _wrapper_content.
  - Select the newest versioned DOSBox-X config with subshell-scoped nullglob,
    broaden the 8.x DOSBox-X migration warning to 8.1.29-8.2.0, fix
    .Xresources/GTK/GL awk parsers, add -r checks before grep, and harden
    /etc/apt/apt.conf.d/90parallel inspection against comments, strings and
    --no-force-unsafe-io.
  - Reconcile README.md Tests with the four-file repository layout, align
    --help and README documentation for MAKEFLAGS, Box64 CALLRET fallback,
    pre-8.2.0 sommelier.conf, and checkpoint upgrades.


9.0.1 - 2026-12-13
------------------

  - Tag saved progress with the script version, Debian codename and
    resource option. Warn when resuming legacy numeric checkpoints.
    Stop automatic resume on a tagged mismatch. Suppress completion
    messages when a failed package request holds the checkpoint.
  - Reject duplicate flags, incompatible interactive start steps and
    nondefault XDG configuration paths for setup and full verification.
  - Protect package holds during direct installs. Retain the in-suite
    update in step 2. Force safe unpack I/O, check for more unsafe APT
    options and stop retries if dependency checks fail.
  - Read multiarch package status one row at a time. Keep existing
    PulseAudio server settings. Report leftover audio rules, explicitly
    unaccelerated GL contexts and versioned DOSBox-X settings.
  - Finish rendering templates before writing them. Recognize managed
    notices only in leading comments. Keep game settings created during
    setup and respect alternate RetroArch, ScummVM and DOSBox-X files.
  - Try /usr/games for unresolved bare commands. Reject an incomplete
    Windows output scan, linked Windows files and ZIP length mismatches.
    Fail verification for changed current-version launchers and linked
    launcher directories.
  - Expand tests for interrupted runs, repeat installation, dependency
    health, configuration migration, archive integrity and diagnostics.
    Document the changes and how to migrate a 9.0.0 installation.


9.0.0 - 2026-12-12
------------------

  - Breaking change. Retire automatic release upgrades. The old
    --upgrade-trixie switch gives migration guidance and exits 2.
    Continue to support ARM64 Bookworm and Trixie on their own suites.
  - Validate arguments before acting. Require a normal user and a
    supported Crostini environment on install and verification runs.
  - Use flock for mutual exclusion. Preserve checkpoints during checks.
    Resume interrupted checks with fresh totals. Keep the checkpoint
    behind failed required packages. Validate reset independently.
  - Create randomized private logs under ~/.ry-crostini/. Rotate only
    installer logs in that directory during provisioning.
  - Back up changed managed files. Preserve unrelated files and all
    existing game configurations. Reject unsafe write destinations.
  - Stop on incomplete APT refresh, unexpected Debian suites, unsafe
    dpkg I/O policy and broken package state. Keep existing holds.
    Remove automatic source edits, autoremove and timer masks.
  - Drop the Bookworm backports dependency. Respect existing audio
    servers and installed codec libraries. Gate versioned audio rules.
  - Leave graphics selection to the session. Move earlyoom, volatile
    journal storage and make parallelism behind RY_TUNE_RESOURCES=1.
  - Remove hard-coded core IDs. Check x86 ELF headers. Read supported
    Linux GOG ZIP payloads without executing their shell prefixes.
    Publish extracted directories only when the target is absent.
  - Check installed package state and launcher contents. Avoid GUI
    version probes, session imports and Sommelier restarts in checks.
  - Add offline regression and integration tests. Update the user guide
    with migration, backup, verification and recovery instructions.


Corrections to historical notes
-------------------------------

The earlier entries below record past decisions. They are preserved
as written. Use README.md for current instructions. Historical timing,
device observations and older test totals have not been reproduced.

  - 9.0.0 and 9.0.1. The offline regression and integration test scripts
    mentioned in these entries are not shipped in this repository tree; see
    README.md for the local static and verification checks.
  - 8.2.0. Debian main supplies different RetroArch builds by release.
    A reference to 1.22.2 does not identify either stock ARM64 build.
    See the Bookworm and Trixie package indexes for version details.
  - 8.1.43. The list names twelve files. Four malformed markers leave
    eight omitted markers. The earlier total of nine is inconsistent.
    BOX64_DYNAREC_FORWARD describes a gap in bytes, not a cache in MB.
  - 8.1.39. GitHub Flavored Markdown permits multiline code spans.
    Single-line spans remain a useful readability convention.
  - 8.1.34. systemctl is-active accepts patterns for loaded units.
    A successful query can indicate just one matching active unit.
  - 8.1.32. The host executable is supplied by bind9-host. Installing
    bind9-dnsutils can pull that package in as a dependency.
  - 8.1.29 and related entries. The unsafe-io option risks data loss.
    PipeWire's 48000 Hz is a sample rate. Quantum is measured in frames.
  - Older backports instructions expired on 2026-08-09. Guest package
    availability depends on the configured repositories. A historical
    cros-im packaging issue does not justify permanent blanket holds.


8.2.0 - 2026-11-19
------------------

  - fix: write preemptive_frames_enable and savestate_file_compression;
    RetroArch 1.22.2 ignored the old key names.
  - fix: select video_driver gl; Debian's arm64 RetroArch is GLES-only.
  - fix: pass --sort-by-rss to earlyoom only off bookworm, whose 1.7 exits 13.
  - fix: call makeself with --target DIR; gog-extract's --target= was refused.
  - fix: export the box64 DynaRec defaults from run-x86, since box64 0.3.4
    never applies a [default] section; drop the unknown DYNAREC_PURGE.
  - fix: remove /var/lib/man-db/auto-update, which the man-db trigger reads.
  - fix: probe nice's result; run-game added nice -5 without CAP_SYS_NICE.
  - fix: count A720 0xd81 and X4 0xd82 as big cores, not A520 0xd80.
  - fix: gate root, architecture and bash on every run, not only in step 1.
  - fix: run step 2's trixie check only after a codename rewrite.
  - fix: skip the tmpfile sweeps when no lock was taken; cap the $HOME walk.
  - fix: strip prompt colors when stderr is not a terminal.
  - exit: usage errors exit 2 (was 1); no verification checks exit 3 (was 2).
  - drop: sommelier.conf; Crostini's sommelier units set the scale and
    accelerators themselves, and Super_L there is held for ChromeOS.
  - drop: the adwaita-icon-theme-full install (no Debian package) and the
    bind9 host install (dnsutils already pulls bind9-host).
  - help: --reset clears the checkpoint and lock, then exits; exit codes 2, 3.
  - cleanup: drop --reset's log branch, the unreachable -* arm and a doubled
    .box64rc log line; head -n 1, tail -n 1, head -n 200.
  - cleanup: split usage, cleanup, check_tool and _parallel_check_tools
    into helpers of 50 lines or fewer; output and exit codes unchanged.
  - comments: Audit=, MAKEFLAGS, glthread, gpu.conf parsing and gog-extract
    match the code; no CHANGELOG 3.8.0 pointer.
  - readme: version line instead of the badge, no manual TOC; exit codes;
    atomic writes without backups; footprint symlinks, units and groups.
  - readme: gl renderer and GLSL presets; box64 defaults; Box32 on trixie; no
    RetroArch 1.21 backport; deb822 headings; bookworm earlyoom list.
  - changelog: kernel.org layout, ASCII, 78 columns; audit-only lists and a
    git show recipe that needs tags dropped; 8.1.43 line count is 3190.


8.1.43 - 2026-08-30
-------------------

  - Idempotence markers restored on 12 of the 25 managed files. Every write
    site is gated on `grep -Fq "ry-crostini:${SCRIPT_VERSION}"`, but the
    emitted content of 12 files never contained that token: nine omitted it
    outright, and `retroarch.cfg`, `dosbox-x.conf`, `run-x86` and `run-game`
    wrote `ry-crostini.sh <version>` with a space where the guard expects a
    colon. Those guards could never match, so the files were rewritten on
    every run instead of only on a version bump -- silently discarding user
    edits each time, and contradicting both the README "self-heal when
    SCRIPT_VERSION advances" contract and the in-file "Re-written on version
    bump" headers. Affected: PipeWire gaming, PipeWire-Pulse gaming,
    WirePlumber ALSA, `sommelier.conf`, `qt.conf`, `retroarch.cfg`,
    `scummvm.ini`, `dosbox-x.conf`, `.box64rc`, `run-x86`, `gog-extract`,
    `run-game`. Each now carries `ry-crostini:@@VERSION@@` in its header
    comment, matching the 13 files that were already correct. Verified by
    rendering every heredoc through the real `sed` substitution and running
    the actual guard against the result: 25/25 match, 0 rewrite-every-run
    files remain.
  - Comment displacement introduced by the v8.1.39/8.1.41/8.1.42 trim passes:
    50 script-flow comments described the block before or after the code they
    sat on. Six sub-step labels were overwritten in the process and are
    restored -- 1g (network reachability), 1i (sommelier), 1p (input group),
    2d (/tmp tmpfs cap), 2e (deb822 migration), 9e (timer cleanup); step 1 now
    reads 1a-1p, step 2 2a-2f, step 7 7a-7h, step 9 9a-9e with no gaps. README
    already referenced "Step 1p" by name under Known Limitations, so the label
    was load-bearing documentation, not decoration.
  - Seven displaced comments were being emitted INTO generated config files
    and described the wrong subject: an unterminated GTK/Qt note trailing
    `sommelier.conf`, an Xft DPI note heading `qt.conf`, an "Input: evdev"
    note above `video_refresh_rate` in `retroarch.cfg`, RetroArch
    core-override and BIOS-directory notes inside `scummvm.ini`, an
    audio-backend note above `cycles=` in the `[cpu]` section of
    `dosbox-x.conf`, and an ionice note above `export MESA_NO_ERROR=1` in
    `run-game`. All replaced with accurate text; the `qt.conf` and
    `scummvm.ini` replacements double as the missing marker headers.
  - Five `# shellcheck disable=SC2031` comments cited hardcoded source line
    numbers (`line 571` twice, `line 560` three times) and all five were wrong
    -- the LOG_FILE-tainting subshell opens at L566. A sixth comment cited
    `(L827)` for the IS_BOOKWORM assignment, which lives at L834. All six now
    name `_parallel_check_tools` and the global-init block by symbol, which
    does not drift when lines move.
  - Four comments were factually wrong about the values they annotated: the
    `/tmp` tmpfs note claimed a 1G cap where the drop-in writes `size=512M`
    (README says 512 MB); the cros-pin note claimed the unit "pins cros
    package versions" where it only removes a stale `cros.list`;
    `BOX64_MAXCPU=0` was labelled "Bigger JIT cache -- 512 MB; default 128
    MB", but upstream box64 `docs/USAGE.md` defines `BOX64_MAXCPU` as maximum
    CPU cores exposed with 0 as the default -- the 512/128 figures belong to
    `BOX64_DYNAREC_FORWARD`, which was itself carrying a
    `BOX64_DYNAREC_NATIVEFLAGS` note for a variable this file never sets. All
    four rewritten against the shipped values and upstream documentation.
  - `check_tool` referenced `_TOOL_OVERRIDES` in a comment; no such identifier
    exists anywhere in the script. Replaced with an accurate description of
    the empty-override (present-only) path it actually guards.
  - Write tmpfiles orphaned by a signal in the `mktemp`..`mv` window.
    `_write_file_impl` tracked nothing at all, and the `_SUDO_TMPFILE`
    variable that `write_file_sudo` does track cannot work at 5 of its 7 call
    sites: 24 of the 26 write call sites are pipeline-fed (`printf ... |
    write_file path`), and a pipeline subshell cannot assign to the parent
    shell, so the trap always saw an empty variable. Replaced with PID-scoped
    tmpfile names (`.tmp_${$}_XXXXXX`, and `$$` does survive a subshell) plus
    a sweep in `cleanup` over `$HOME` and the four managed `/etc` roots, which
    works regardless of subshell scope. The `_SUDO_TMPFILE` block is kept for
    the two redirect-fed sites that do run in the main shell. Measured over 8
    mid-write SIGINTs: 4 orphans on 8.1.42, 0 on 8.1.43; over 20 iterations,
    0. Confirmed the sweep is PID-scoped and bounded -- a foreign-PID tmpfile,
    a legacy-named tmpfile, an unrelated sibling file, and a matching name
    outside `$HOME` all survive untouched, and the `/etc` pass uses `sudo -n`
    so it can never prompt from inside a trap.
  - Cleanup trap told the user to "Re-run to resume from checkpoint" for
    failures that happened before the lock was taken -- argument errors, the
    `--reset` non-interactive refusal -- where no step had run and no
    checkpoint existed. Gated on `$_LOCK_ACQUIRED`; pre-lock failures now
    report that nothing was changed.
  - Housekeeping: 4 comments carried a stray leading space that broke
    indentation alignment; a stale "libavcodec-extra is now included above"
    note was removed; the two-line fontconfig comment block was collapsed to
    one line per the v8.1.39 convention; `optimisation` -> `optimization` in
    `.box64rc`, `catalogue` -> `catalog` and `defence` -> `defense` in the
    docs.
  - README -- `run-x86 --help` was documented as listing available backends;
    it prints a fixed usage string and the dispatch order, and the text now
    says so. Signal-handling row updated to reflect that both plain and sudo
    write tmpfiles are tracked.
  - Validation: `bash -n` clean; `shellcheck -S style` clean except the 4
    documented SC2030 subshell-scope notes. Every guarded user-writable file
    was exercised end-to-end through its real guard-and-write block: 19/19
    write on run 1 and skip on run 2, 19/19 emitted artifacts carry the
    marker, modes 644 config / 700 wrapper, 0 stray tmpfiles. Generated
    wrappers pass `bash -n`, report `v8.1.43`, and honor exit 2 on usage
    errors; the generated `fonts.conf` parses as XML. Signals exit
    130/143/129/131 with the lock released. 25/25 marker guards satisfied; 0
    hardcoded line references; 0 duplicate script-flow comment texts; 0
    dangling comment referents; 0 stacked comment blocks; 0 comment-indent
    anomalies; sub-step label sequences contiguous; 0 CR bytes, 0 trailing
    whitespace, 0 tabs, 0 script-flow comments over 120 bytes. `--version`
    reports 8.1.43. Line count 3191 -> 3190.


8.1.42 - 2026-04-16
-------------------

  - Comment trimming. 102 comment lines exceeding 120 bytes tightened to <=120
    bytes each. Technical content (byte offsets, URLs, kernel/box64 version
    pins, CLI flags, CPU part IDs) preserved; verbose explanatory prose
    removed. Heredoc content (config files, embedded wrapper scripts) and `#
    shellcheck` directives untouched per the v8.1.39 convention.
  - CHANGELOG -- audit-meta language removed: 9 preamble bullets (`Audit
    fixes. Exhaustive pass on vX surfaced N HIGH/MED/LOW...`, `After
    re-verification, N findings were retracted`, `- Retracted -- ...`) dropped
    across all historical entries. 36 fix bullets had their severity prefix
    (`- HIGH --`, `- MED --`, `- LOW --`, `- INFO --`, `- POLISH --`, `-
    SC####--`) stripped, leaving plain bullets describing what changed.
  - Validation: `bash -n` clean; `shellcheck -S warning` clean; 2 documented
    SC2030 notes remain. `--version` reports 8.1.42. No code-path changes;
    comments and CHANGELOG only.


8.1.41 - 2026-04-16
-------------------

  - Comment trimming. Header block at L2-12 (11 lines of prose separated by
    blank `#` paragraph breaks) collapsed to a single line. Secondary 2-line
    block at L224-225 (`# Logging` + `_LOG_READY` rationale) merged into one
    line with em-dash separator. No logic changes; heredoc content and `#
    shellcheck` directives untouched.
  - Validation: `bash -n` clean; `shellcheck -S warning` clean; 2 documented
    SC2030 notes remain. `--version` reports 8.1.41.


8.1.40 - 2026-04-16
-------------------

  - L234 (v8.1.39) cleanup trap + pre-creation exit -> 0644 log file: any
    `exit` path before the umask-077 subshell created LOG_FILE (e.g. typo
    `--helpp`, `date` failure at L25, read-only $HOME) triggered the EXIT
    trap's `_cleanup_warn` -> `warn()` -> `printf ... >> "$LOG_FILE"`, which
    created the file at the process's default umask (0022 -> 0644). This is a
    security regression vs. the required 0600 for a file that accumulates sudo
    command output, env var dumps, and system config. Not hypothetical --
    repro'd end-to-end: `bash ry-crostini.sh --helpp` left
    `~/ry-crostini-*.log` at 0644 containing the WARN line. Fix: added
    `_LOG_READY=false` sentinel at global init, flipped `true` only after the
    umask-077 subshell creates LOG_FILE successfully; gated all `>>
    "$LOG_FILE"` writes in `log`/`warn`/`err`/`_cleanup_warn` on
    `$_LOG_READY`. Pre-creation exits now write only to stderr and leave no
    file on disk. Repro confirms.
  - L334 `get_checkpoint` missing upper-bound: validated STEP_FILE content
    with `^[0-9]+$` but no `<= 13` check. A corrupted or hand-edited
    checkpoint of `999` passed the regex; `should_run_step N` (N > 999) was
    always false; all 13 steps silently skipped;
    `_verify_pass+_verify_fail+_verify_warn=0` triggered the "NO CHECKS RAN"
    summary and the script exited 0 with nothing done. Fix: tightened
    validator to `[[ "$val" =~ ^[0-9]+$ ]] && [[ "$((10#$val))" -le 13 ]]`;
    `10#` prefix defends against an edited file with a leading zero (`08` /
    `09` would otherwise hit the bash octal trap under arithmetic). Invalid
    values now emit a WARN, fall back to 0, and run from step 1. Repro
    confirms 999/14/08 all handled; 13 (valid max) cleanly skips; 012
    correctly resolves to decimal 12.
  - L710 pre-scan argv loop silently ignored unknown `-*` options: `bash
    ry-crostini.sh --helpp` (typo) passed through the pre-scan without
    matching any case arm, reached the LOG_FILE creation block which
    successfully created the file, then died in the main parser with "Unknown
    option". Combined with the 0644 regression above, this left every typo as
    an orphan. Fix: added explicit allowlist (`--interactive`,
    `--upgrade-trixie`, `--from-step=*`, `--from-step`, `--verify`, `--force`)
    plus catch-all `-*) printf 'ERROR: ...' >&2; exit 1` in the pre-scan.
    Known options pass through to the main parser unchanged; unknown `-*` dies
    immediately before LOG_FILE creation. Bare-word args still defer to the
    main parser so its error message wins. Also tracks `--` sentinel with a
    `$_pre_past_ddash` flag so `bash ry-crostini.sh -- --helpp` does not
    falsely reject (everything past `--` is ignored).
  - L735 `--from-step=` error messages: prior single message `--from-step
    requires a number 1-13 (got '${_from}')` rendered as `(got '')` for empty,
    which reads like a bug in the error handler itself. Split into three
    distinct messages -- `got empty value` / `got non-numeric 'abc'` / `got
    out-of-range '99'` -- so the user immediately knows which malformation to
    fix.
  - L236,L242,L248,L296 `$_LOG_READY && printf ... >> "$LOG_FILE" 2>/dev/null
    || true` flagged `A && B || C is not if-then-else`. The logic was correct
    (both branches safe) but the idiom is fragile under refactor. Fix:
    converted all four sites to `if $_LOG_READY; then ...; fi` form.
    Shellcheck now clean at `-S warning` and `-S info`; only the 2 documented
    SC2030 subshell-scope notes remain (intentional parallel counter pattern).
  - Comment trimming. Two multi-line comment blocks introduced in v8.1.40 (the
    `_LOG_READY` rationale at L225 and the pre-scan rationale at L694)
    collapsed to single lines per the v8.1.39 convention. Detailed rationale
    preserved in this CHANGELOG entry.
  - Validation: `bash -n` clean; `shellcheck -S warning` clean; `shellcheck`
    default clean except the 2 documented SC2030 notes. End-to-end repro:
    `--helpp`, `--from-step=`, `--from-step=abc`, `--from-step=99`,
    `--from-step=13`, corrupt checkpoint 999/14/012/08, legitimate `--help` /
    `--version` -- all behave as designed, none leave an orphan log,
    `--version` run leaves $HOME empty. Line count: 3184 -> 3202 (+18 net for
    sentinel init, gating, argv allowlist, validator tightening, error-message
    split; offset by the two comment trims).


8.1.39 - 2026-04-16
-------------------

  - Comment trimming. 49 script-flow comments exceeding 200 chars trimmed to
    concise single-line summaries. Historical context, alternative-approach
    rationale, and prior-version references moved to CHANGELOG where they
    originated. Heredoc content (config files, embedded scripts) and
    shellcheck directives untouched.
  - README -- fixed 2 inline code spans that crossed line breaks (L359-360,
    L470-471). GitHub Flavored Markdown does not support multi-line inline
    code; backtick pairs must stay on one line. Joined the wrapped lines.
  - README -- TOC and anchor audit: 33 internal links validated against
    GitHub's anchor generation rules; 0 broken.
  - Validation: `bash -n` clean; `shellcheck -S warning` clean; line count
    3184 (unchanged -- comment content shortened, no lines added or removed).
    README 553 -> 551 (-2 joined lines).


8.1.38 - 2026-04-16
-------------------

  - L1083,1102,1118,1133,1147,1159 `_unused` variable leak: interactive
    prompts used `read -r -t 300 _unused </dev/tty` six times but never unset
    the variable, leaking it into scope for the rest of the script. Fix:
    replaced `_unused` with `_` (bash throwaway variable), eliminating the
    leak entirely.
  - L1227 redundant `IS_BOOKWORM=true` inside step 2: identical assignment
    already performed at global init L827 under the same condition
    (`!UPGRADE_TRIXIE && codename==bookworm`). Fix: removed the redundant
    assignment; added a comment cross-referencing L827.
  - L1436 `mv` without `--` separator in systemd unit ExecStart: all other mv
    calls in the script use `mv --` for defensive path handling. The operands
    here are fixed literal paths (`/etc/apt/sources.list.d/cros.list` ->
    `/etc/apt/cros.list.regenerated`) so risk was zero, but the inconsistency
    conflicted with the project's coding standard. Fix: added `--`.
  - Validation: `bash -n` clean; `shellcheck -x -s bash` unchanged (4
    documented SC2030 notes). Line count: 3184 -> 3184 (net 0; -1 removed
    redundant assignment, +1 replacement comment).


8.1.37 - 2026-04-15
-------------------

  - L198 `_progress_resize` missing rows>=5 floor: `_progress_init` guards
    against terminals <5 rows but `_progress_resize` (SIGWINCH handler) did
    not -- a resize to <5 rows emitted `\e[1;Nr` with N<=3 (DECSTBM bottom <
    safe minimum). On rows=1, the value collapsed to `\e[1;0r` (bottom < top),
    invalid per ECMA-48; xterm ignores it but other terminals may corrupt the
    scroll region. Fix: added `if [[ "$rows" -lt 5 ]]` guard that disables
    progress and resets the scroll region to the full window, mirroring
    `_progress_init`'s L158 guard.
  - L93-99 cleanup `_SUDO_TMPFILE` path-prefix check: `sudo rm -f --
    "$_SUDO_TMPFILE"` ran with no sanity check on the path. The variable is
    only set by `write_file_sudo` from `sudo mktemp "$(dirname
    "$dest")/.tmp_XXXXXXXX"`, so the present code was safe -- but the variable
    is global and a future code path that mis-sets it would have full sudo
    file deletion. Fix: added `[[ "$_SUDO_TMPFILE" == */.tmp_* ]]` path-prefix
    gate before the `sudo rm`; refusal path warns via `_cleanup_warn`.
    Defense-in-depth only.
  - L1917-1919 step 7 fontconfig fc-cache redundancy: fontconfig at L1949
    aliases monospace -> Fira Code, then fc-cache runs at L1957 -- but
    `fonts-firacode` was first installed in step 8 (L2001). First-run fc-cache
    rebuilt without Fira Code; step 8's dpkg postinst then triggered a second
    ~5 s rebuild with the font present. Fix: pre-install `fonts-noto
    fonts-firacode` via `install_pkgs_best_effort` in step 7 before the
    fontconfig write. Step 8's identical install becomes a no-op (apt sees
    packages as already-installed). Idempotent.
  - Condensing: removed double blank line between verify counter init and step
    11 (L2609); merged consecutive `unset` statements (L3100-3101) into single
    line. Net -2 lines.
  - README docs -- Exit codes table: added signal exit rows (129/130/131/143
    for SIGHUP/SIGINT/SIGQUIT/SIGTERM) and tightened exit 0 wording to match
    `--help` output ("Success -- all steps completed, verification passed").
    Prior README table only documented 0/1/2; readers integrating with CI or
    wrapper scripts missed the 128+N signal codes.
  - README docs -- Gaming Reference sections: annotated DOSBox-X references
    with bookworm fallback to vanilla `dosbox` in four places (Section intro,
    Compatibility Tiers table, Native ARM64 Emulators table, Game Launcher
    examples). Previously the bookworm/trixie binary split was only mentioned
    in the Installation Steps table (L174) and the v8.1.34 changelog; new
    readers scanning the Gaming Reference saw unqualified "DOSBox-X"
    references. Symmetric annotation for box64 added to the `run-game run-x86`
    example.
  - Validation: `bash -n` clean; `shellcheck -x -s bash` unchanged (4
    documented SC2030 notes). Line count: 3173 -> 3184 (+13 fixes, -2
    condensing = +11 net).


8.1.36 - 2026-04-14
-------------------

  - L547-L600 `_parallel_check_tools` teardown race: on SIGINT during `wait`,
    cleanup() rm -rf'd `$_PARALLEL_TMPDIR` out from under still-running
    children, leading to ENOENT spam on every printf from backgrounded
    check_tool subshells that outlived the parent. Fix: added global
    `_PARALLEL_PIDS` array populated post-dispatch and cleared after `wait`;
    cleanup() now kills + waits on those pids before unlinking the tmpdir.
    Closes the race window.
  - L548-L557 `_PARALLEL_TMPDIR` exposure not atomic with mktemp -d: a signal
    between the successful mktemp and the assignment would leak the dir
    (cleanup saw empty variable). Fix: moved the assignment immediately after
    the mktemp success branch with no intervening statements, and updated the
    surrounding comment to note the invariant.
  - L674-L688 pre-scan argv loop did not honor the `--` end-of-options
    sentinel and did not detect `--reset`. Two defects: (1) `bash
    ry-crostini.sh -- --help` ran `usage` even though the main parser at the
    (unchanged) `--) break ;;` arm correctly stops option processing on `--`;
    (2) `--reset` passed through pre-scan and unconditionally created the log
    file at L685, which `--reset` then immediately rm'd one branch later --
    and on a read-only $HOME the L687 `exit 1` fired before `--reset` could
    run, making recovery impossible. Fix: added `--) break ;;` to the pre-scan
    case; added `--reset) _pre_reset=true ;;` alongside the help/version arms;
    guarded log-file creation on `! $_pre_reset`. The main parser's `--reset`
    handler is unchanged and its `rm -f -- "$LOG_FILE"` is now a no-op on a
    file that was never created.
  - L1013 step 1f warn message: `chrome://flags#crostini-gpu-support` missing
    the `/` between `flags` and `#`. Every other site in the script (L1047,
    L1051, L1056) and every site in README.md uses the canonical
    `chrome://flags/#crostini-gpu-support`. Cosmetic only -- Chrome's omnibox
    accepts both forms and `open_chromeos_url` is never called with the broken
    form -- but the warn string is copy-pasted by users into the address bar,
    and the inconsistency was noise. Fixed.
  - L1048-L1054 step 1i sommelier active-unit check: `list-units
    'sommelier@*.service'` only matched the Wayland instance, not the
    `sommelier-x@` X11 bridge. A system running only the X11 bridge (rare but
    observed on `--from-step=2` recovery runs where sommelier.service didn't
    come up but sommelier-x.service did) logged "not yet active" incorrectly.
    Fix: added `'sommelier-x@*.service'` to the same list-units call,
    symmetric with the step 11 verification check at L2711 which already
    matched both.
  - L2155 and L2313 `apt-cache policy` Candidate: parsing is locale-sensitive.
    On a container where the user's terminal set `LANG=de_DE.UTF-8` (or
    similar) before the script exports LANG via
    `/etc/profile.d/ry-crostini-env.sh` (which is only sourced at login, not
    by the current non-login bash process), `Candidate:` would be rendered as
    `Kandidat:` or localized variant, causing awk to return empty and the
    per-package unrar/box64 probes to silently skip the install. Fix: prefixed
    both calls with `LC_ALL=C apt-cache policy ...`. Probe is now
    locale-invariant.
  - L2635 step 11 env.d parser did not trim leading whitespace before the
    blank/comment-line test, so an indented `    # comment` line passed the
    `\#*` glob test and leaked into the `env KEY=VAL glxinfo` argv (rejected
    downstream by the key-charset validator, but the inconsistency with the
    step 13 re-import parser at L3098-L3102 was real). Fix: added a
    leading-whitespace strip before the blank/comment test, mirroring the step
    13 parser's whitespace handling.
  - L2872-L2891 Qt theme package checks used `dpkg -s` which returns 0 for
    install/half-installed/half-configured/config-files states, potentially
    marking a broken install as [ok]. Fix: replaced all four with `[[
    "$(dpkg-query -W -f='${Status}' <pkg> 2>/dev/null)" == "install ok
    installed" ]]` exact-equality match. Symmetric with the step 6 pulseaudio
    dpkg-query check at L1671.
  - L2787 shared-directory replay loop used unprefixed `d` as its loop
    variable, inconsistent with the project-wide `_name` convention for
    throwaway loop vars; `unset d` at L2793 cleaned it up but a future
    same-name variable in the enclosing scope would have silently shadowed.
    Fix: renamed `d` -> `_d` throughout the loop and in the cleanup `unset`.
  - README docs -- Quick Start `sudo true; git clone ...; cd ry-crostini &&
    bash ry-crostini.sh` changed to `sudo true && git clone ... && cd
    ry-crostini && bash ry-crostini.sh`. A failing `sudo true` (three wrong
    passwords) no longer leaves the user in `ry-crostini/` with no cached
    creds and a fresh internal-sudo prompt at the first apt call.
  - README docs -- Generated Files table: `.box64rc` and
    `dosbox-x/dosbox-x.conf` rows annotated `(trixie-only)` for readers
    scanning the table without the preamble.
  - README docs -- Cloud Gaming table: Amazon Luna split out to its own [!]
    Prime-only row noting the 2026-04-10
    storefront/BYOL/third-party-subscription shutdown and the 2026-06-10
    a-la-carte streaming sunset. Luna remains viable for Prime-tier and Luna
    Premium subscribers on the ~155-title catalog.
  - CHANGELOG -- added a preamble note at the top of the file explaining that
    line-number references in historical entries reflect the state at each
    version's commit and drift with subsequent edits.
  - Validation: `bash -n` clean; `shellcheck -x -s bash` unchanged (still 4
    documented SC2030 notes, now at L565-566 after the inserted
    `_PARALLEL_PIDS` tracking code). Line count: 3157 -> 3173 (+16 net: +12
    for the cleanup-trap pid-kill block, +3 for the pre-scan sentinel/reset
    arms, +1 for the env.d whitespace-trim line).


8.1.35 - 2026-04-14
-------------------

  - L1211 bookworm-backports existence probe: regex
    `^[[:space:]]*(deb|URIs:)[^#]*bookworm-backports` correctly caught the
    one-line and deb822-URIs forms, but missed the deb822 case where
    `bookworm-backports` lives on the `Suites:` line (the normal layout --
    `URIs:` carries the mirror hostname only). Effect: a user who had already
    migrated backports to deb822 would trip a false-negative and the script
    would write a duplicate `bookworm-backports.list`. Fix: added `Suites:`
    branch -> `^[[:space:]]*(deb|URIs:|Suites:)[^#]*bookworm-backports`.
    Empirically reproduced with a minimal deb822 fixture.
  - L1219 `--upgrade-trixie` codename guard: the elif accepted any non-trixie
    non-empty codename (sid, unstable, bullseye, experimental), even though
    the rewrite path assumes the source is bookworm. Effect: rewriting
    sid->trixie would be a silent downgrade; bullseye->trixie would skip a
    release and leave broken package dependencies. Fix: explicit `elif [[
    "$_cur_codename" == "bookworm" ]]` -- any other non-trixie codename now
    falls through to the final `die` branch.
  - L2091 `/etc/profile.d/ry-crostini-env.sh` `MAKEFLAGS`: set `-j${n}` with
    no load-average cap. On a 4 GB SC7180P, parallel C++ builds (e.g.
    rebuilding mesa, libvirglrenderer, or a box64 fork from source) could
    schedule more work than RAM allows and trigger the OOM killer before
    earlyoom's `--prefer` list reaps. Fix: `MAKEFLAGS="-j${_ry_nproc:-2}
    -l${_ry_nproc:-2}.0"`. The load-average cap tells make to stop spawning
    new jobs when the 1-minute load average exceeds the job count, which
    throttles before RAM exhaustion.
  - L2929 earlyoom `--prefer` regex sanity re-check: step 11 verify accepted
    any `(\w|\w)` alternation, so a parenthesized-but-garbage value (e.g.
    `(foo|bar)`) would pass even though earlyoom would reap nothing useful.
    Fix: require at least one known gaming process name in the alternation ->
    `\([^)]*(retroarch|wine|dosbox|dosbox-x|scummvm|box64)[^)]*\)`. Note step
    3's write-time validation is left looser (it only needs to catch
    `--prefer` regex truncation from a bad sed substitution) because by
    construction the content it just wrote always contains a known name; the
    stricter check belongs in verify where the source of corruption is
    arbitrary.
  - L3110 environment.d quote-strip: handled matched `"..."` / `'...'` pairs,
    but a lone opening quote (`"foo`, `bar'`) passed through with the quote
    intact and was exported as a literal. Low risk since files are
    script-written, but the parser is also designed to tolerate user-edited
    config. Fix: added a final `elif` that detects any remaining
    opening-or-closing quote and `continue`s the line, skipping malformed
    entries silently (matches the existing "skip pathological lines"
    convention).
  - L1755, L3133 readiness-poll loops: `for _i in 1 2 3 4 5 6 7 8 9 10 11 12
    13 14 15 16 17 18 19 20 21 22 23 24 25` replaced with `for _i in {1..25}`.
    Style only; semantics identical. Used twice -- PipeWire/WirePlumber
    restart poll in step 6 and sommelier restart poll in step 13.
  - multi-line `#` comment blocks: v8.1.32 collapsed most wrapped-prose
    multi-line comments into single lines, but six two-line blocks survived.
    Collapsed into single lines this cycle: L281 `_strip_log_ansi` (mktemp +
    GNU-sed notes), L815 sudo keepalive rationale (now one 600-char line),
    L930 GTK 3/4 heredoc banner, L1831 GTK 2 heredoc banner, L2673 vulkaninfo
    parser note, L2717 configured-vs-live GTK read note. The top-of-file
    banner (L2-L12) is intentionally left structured -- it is a
    visually-separated header, not wrapped prose, and collapsing it would push
    a single comment line past 1 kB. Total file comment-block regression
    surface is now zero consecutive `#` lines outside the banner and the `#
    shellcheck` directives.
  - Validation: `bash -n` clean; `shellcheck -f gcc -s bash` unchanged (still
    4 documented SC2030 notes at L558-559); `--version` and `--help`
    smoke-tested. F1 deb822 and F4 earlyoom stricter regex both verified
    empirically with positive and negative fixtures. Line count: 3162 -> 3157
    (-5 net: -6 from six comment-block collapses, +1 from F5 lone-quote elif).


8.1.34 - 2026-04-14
-------------------

  - wrapper shebangs (run-x86 L2368, gog-extract L2441, run-game L2525): first
    line was `# !/usr/bin/env bash ...` (comment with space between `#` and
    `!`), not a valid shebang. Kernel execve returned ENOEXEC; bash parents
    caught it and re-exec'd via bash (interactive use worked), but dash/sh
    parents ran the file in-place and died on `set -o pipefail` line 3. Broken
    contexts: systemd ExecStart (no shell fallback -- "Exec format error"),
    cron, xdg-open, `system(3)`, Makefile recipes. Fix: line 1 is now exactly
    `#!/usr/bin/env bash`; the descriptive comment moved to line 2. Reproduced
    pre-fix with `dash -c './run-x86 ...'` -> "Illegal option -o pipefail";
    verified post-fix works under both dash and bash.
  - step 12 verify could not detect the shebang defect above. Added a `head
    -c2` check for `#!` on all three wrappers; failures increment
    `_verify_fail` and block checkpoint advance, matching the earlyoom regex
    sanity-check pattern.
  - RetroArch/ScummVM/DOSBox-X/.box64rc configs (L2159, L2210, L2238, L2323)
    used plain `[[ ! -f ... ]]` guards with no `ry-crostini:${SCRIPT_VERSION}`
    marker. Version bumps to these files (v8.1.29 aspect/rate, v8.1.31
    fastforward/video_smooth, v8.1.31 box64 NATIVEFLAGS removal, etc.)
    silently did not apply to existing installs, contradicting the README "21
    files self-heal" claim. Fix: added `ry-crostini:@@VERSION@@` markers to
    all four heredocs and switched guards to the standard self-heal pattern
    (`! -f || ! grep -Fq marker`). First-line comments now state "Re-written
    on version bump; manual edits below this line will be overwritten on
    script upgrade" -- explicit contract change from v8.1.33's "edit freely
    afterward". Marker file count: 21 -> 25 (22 configs + 3 wrappers).
  - L1210 `grep -rq "bookworm-backports" /etc/apt/sources.list
    /etc/apt/sources.list.d/` substring-matched any file content including `#`
    comments. A stray comment containing the literal string would silently
    suppress the backports enable, leaving pipewire/wireplumber on stock 0.4.x
    and voiding the WirePlumber JSON config at L1721 (JSON format requires
    WP >=0.5). Fix: anchored to active lines via `grep -rEq
    '^[[:space:]]*(deb|URIs:)[^#]*bookworm-backports'`. Covers both one-line
    and deb822 formats; excludes trailing comments.
  - step 11 verify had no `check_file` for
    `/etc/apt/sources.list.d/bookworm-backports.list`. README Section
    Generated Files listed it as a system artifact on the bookworm path. Fix:
    added `$IS_BOOKWORM && check_file ...` near L2846.
  - L1041 step 1i sommelier detection: `systemctl --user is-active --quiet
    'sommelier@*.service'` was dead code (is-active treats its argument as a
    literal unit name, no glob expansion). Dropped the dead branch; the
    `list-units` pattern path is kept as the sole check. Saves one fork per
    run.
  - L1365 (tmp.mount.d override.conf) and L1403
    (ry-crostini-cros-pin.service): marker-check grep used `sudo grep -Fq`,
    but both files are written mode 644 by `write_file_sudo`. Dropped the
    unnecessary `sudo`; now symmetric with L1168 (APT_PARALLEL).
  - L1278 `_sfile_bak="/etc/apt/$(basename "$_sfile").pre-trixie"`: added `--`
    argument separator to `basename` for portability consistency with L1274.
  - L282 `_strip_log_ansi` sed uses `\x1b` / `\x07` hex escapes (GNU sed
    extension). Added inline comment documenting the GNU sed dependency.
  - Validation: `bash -n` clean; `shellcheck -S style` unchanged (still 4
    documented SC2030 notes at L558-559). Line count: 3140 -> 3162 (+22 net --
    12 for shebang split, 17 for verify shebang-check loop, 4 for marker
    guards, -11 for other).


8.1.33 - 2026-04-14
-------------------

  - `get_checkpoint()` (L305): `val="$(cat "$STEP_FILE" 2>/dev/null)"` -> `{
    read -r val < "$STEP_FILE"; } 2>/dev/null || { warn ...; }`. Eliminates
    cat fork on cold-start checkpoint read. NOTE: `$(<file)` cannot be used
    here -- `inherit_errexit` (set at L17) propagates the command
    substitution's redirection failure past the `||` guard, aborting the
    script on unreadable file. The `read` builtin avoids this because the
    redirection happens in the outer shell context, not in a subshell.
  - Step 1p (L1144): `id -nG | tr | grep -qx` -> `[[ " $(id -nG "$_ry_user") "
    != *" input "* ]]`. Eliminates pipefail/SIGPIPE fragility where `grep -q`
    closes stdin on first match and propagates 141 upstream, causing the
    non-matching branch to fire even when the user IS in the `input` group.
    Latent only because `id -nG` output fits the pipe buffer; fallback usermod
    -aG was idempotent.
  - Step 6 (L1664): `dpkg -l pulseaudio | grep -q '^ii'` -> `[[ "$(dpkg-query
    -W -f='${Status}' pulseaudio 2>/dev/null)" == "install ok installed" ]]`.
    Same pipefail/SIGPIPE pattern eliminated; also replaces loose `^ii` anchor
    with exact Status match.
  - Step 11 verification readback (L2706, L2728): `grep ... | head -1 | cut
    -d= -f2 || echo default` -> `awk -F= '/^gtk-theme-name/{print $2; exit}'
    ... || echo default`. Single awk pass -- no pipeline. Previous pattern
    could produce `<real-value>\ndefault` as the captured string under SIGPIPE
    (reproduced empirically at 100k-match scale); harmless in practice because
    real config files contain exactly one matching line per grep.
  - Step 11 Xft.dpi readback (L2708): `grep | head -1 | awk` -> single `awk
    '/^Xft\.dpi:/ {print $2; exit}'`. Same fragility pattern.
  - Step 11 Vulkan parse (L2663-2664): `printf | grep | head -1 | cut | xargs
    -r` -> single awk here-string with gsub trim. Same fragility pattern.
  - Step 11 WirePlumber version probe (L2874): `timeout | grep | grep -oE |
    head -1` -> `timeout | awk` single pass with `match()`.
  - Step 11 pactl Server Name readback (L2751): `timeout | grep | cut | xargs
    -r` -> `timeout | awk` single pass with sub() trim.
  - Step 2f ry-crostini-cros-pin.service: dropped `DefaultDependencies=no`.
    The directive is intended for early-boot units (before sysinit.target),
    but the unit is `WantedBy=multi-user.target` which runs well after root-fs
    availability in Crostini. Nonstandard but harmless under the old directive
    -- removed for correctness.
  - Step 1 interactive prompts (6x): `read -r -t 300 _ </dev/tty` -> `read -r
    -t 300 _unused </dev/tty`. Avoids writing to bash's reserved `$_`
    (last-arg placeholder); style only.
  - Self-heal markers added to 9 files that previously checked only file
    existence: `sommelier.conf`, `gtk-3.0/settings.ini`,
    `gtk-4.0/settings.ini`, `.gtkrc-2.0`, `qt.conf`, `.Xresources`,
    `.icons/default/index.theme`, `tmp.mount.d/override.conf`,
    `ry-crostini-cros-pin.service`. Total self-heal count: 12 -> 21 (18
    configs + 3 wrappers). `.Xresources` uses `!` marker comment (X resource
    database convention); all others use `#`. Verified that the GTK
    `[Settings]`-header parser, the env.d KEY=VALUE parser at L3065-3099, and
    the gpu.conf env parser at L2612 all correctly skip the new comment lines.
  - Empirical verification of all fixes under `set -euo pipefail` +
    `inherit_errexit`. SIGPIPE repro tests confirm fixed patterns no longer
    trigger pipefail propagation. bash -n and shellcheck -S style unchanged (4
    documented SC2030 subshell notes).
  - Line count: 3130 -> 3140 (self-heal guards add ~10 lines net).


8.1.32 - 2026-04-14
-------------------

  - Comments: collapsed wrapped multi-line `#` comment blocks to single lines
    throughout the script. `# shellcheck` directive lines kept standalone
    (required for recognition). 3181 -> 3130 lines.
  - Logging: `log`/`warn`/`err` now use `printf '%(%T)T' -1` bash 4.2+ builtin
    instead of forking `date +%T` per call. Eliminates O(N) forks across a
    full run (~100+ calls).
  - `check_tool`: documented the `$flag` unquoted-expansion invariant (SC2086
    suppression is safe because `$flag` is sourced exclusively from the
    `_TOOL_VER_FLAG` associative array or the hardcoded `--version` default).
  - `_TOOL_VER_FLAG`: removed redundant `-g` from `declare -gA` (already at
    global scope).
  - Sudo keepalive: `disown "$_SUDO_KEEPALIVE_PID"` -> `disown` (no args =
    most-recent job, canonical per bash(1) JOB CONTROL).
  - Step 1g: guard `curl` network probe with `command -v curl` check; curl is
    preinstalled on Crostini but the contract was unstated, and
    `--from-step=1` on a minimal container would have dereferenced a missing
    binary.
  - Step 1h/1p: 6x `$(whoami)` forks replaced with `${USER:-$(id -un)}`
    (cached in `_ry_user` in step 1p). Handles edge case of unset `$USER`
    (sudo -i, cron) while eliminating redundant forks on the common path.
  - Step 3: `bind9-host` split by codename -- bookworm keeps `bind9-host`,
    trixie installs `bind9-dnsutils` (which provides `host(1)` after the bind9
    package reshuffle).
  - profile.d MAKEFLAGS: dropped inert `2>/dev/null` from `[ "${_ry_nproc:-2}"
    -gt 4 ]` (test builtin errors don't reach stderr for well-formed
    comparisons).
  - Step 11 gpu.conf env parser: validate key charset
    (`^[A-Za-z_][A-Za-z0-9_]*$`) before passing to `env KEY=VAL glxinfo`.
    Defends against malformed config lines where the LHS contains whitespace
    or shell metachars.
  - `usage()`: added EXIT CODES section documenting 0/1/2/129/130/131/143 --
    previously only discoverable by reading the source.
  - Header Date: 2026-04-13 -> 2026-04-14 (aligned with v8.1.31 CHANGELOG
    entry).


8.1.31 - 2026-04-14
-------------------

  - Earlyoom: removed dead `-p` flag from EARLYOOM_ARGS. Debian earlyoom(1)
    manpage states `-p` is silently ignored when run through the default
    systemd service (which is how the script enables it). To actually protect
    earlyoom from the OOM killer, edit the systemd unit (`systemctl edit
    earlyoom`) and set `OOMScoreAdjust=-100`.
  - Journald volatile.conf: added `MaxLevelStore=warning` (default `debug`
    floods 50 MB volatile cap with info/debug noise on a 4 GB system),
    `Compress=no` (volume already minimal under warning floor + 50 MB cap;
    saves CPU on Cortex-A55 efficiency cores), and `Audit=no` (audit subsystem
    unreachable in unprivileged Crostini LXC).
  - RetroArch retroarch.cfg: added `config_save_on_exit = "false"` (upstream
    default true; prevents accidental overwrite of tuned settings via menu
    interaction), `fastforward_ratio = "3.0"` (upstream default 0.0=unlimited;
    uncapped fast-forward thermal-throttles SC7180P), `video_smooth = "false"`
    (upstream default true; nearest-neighbor for pixel-perfect retro on OLED),
    `video_scale_integer = "true"` (upstream default false; clean integer
    scaling).
  - Box64 [default]: removed redundant `BOX64_DYNAREC_NATIVEFLAGS=1`. Verified
    against Debian Trixie 0.3.4 manpage -- the default is already 1 ("Use
    native flags when possible. [Default]"). Explicit setting was a no-op.


8.1.30 - 2026-04-13
-------------------

  - `_has_capture_dev()`: replaced `find /dev/snd | grep -q` pipeline with
    glob loop. Pipefail-immune; covers all four call sites (steps 1, 6, 11).


8.1.29 - 2026-04-13
-------------------

  - Box64 [default]: BOX64_DYNAREC_ALIGNED_ATOMICS 1->0 and
    BOX64_DYNAREC_DIRTY 1->0 (upstream USAGE.md: both can SIGBUS/crash;
    per-game only).
  - Box64 [default]: BOX64_MAXCPU 4->0 (restore upstream default; run-game
    already taskset-pins to A76 big cores).
  - APT: added `DPkg::Options:: "--force-unsafe-io"` to 90parallel; reduces
    eMMC write amplification.
  - Earlyoom: re-added `-r 3600` to EARLYOOM_ARGS (default 1s report flooded
    the 50 MB volatile cap).
  - profile.d MAKEFLAGS comment: dropped stale BOX64_MAXCPU=4 reference; -j4
    cap is OOM protection.
  - DOSBox-X (trixie): added `aspect=true` under [sdl] and `[mixer]
    rate=48000` (matches PipeWire quantum).
  - WirePlumber ALSA: added `~alsa_input.*` match in 51-crostini-alsa.conf;
    virtio-snd capture PCMs were defaulted.
  - RetroArch: audio_latency 64->32 ms; added `video_refresh_rate =
    "60.000000"` (required for DRC AV sync on virgl).
  - run-game: added `-t` to ionice (Crostini eMMC may use 'none' scheduler).
  - Journald volatile.conf: removed inert `SystemMaxUse`/`SystemMaxFileSize`;
    added `ForwardToSyslog=no`.


8.1.28 - 2026-04-13
-------------------

  - README condensation pass (-11 lines, no content removed): step 6 inline
    version numbers, Generated Files intro, system/user prose,
    run-game/Atomic-writes cells,
    Vulkan/WirePlumber/Flatpak/Sommelier/Controller limitations.


8.1.27 - 2026-04-13
-------------------

  - Fixed 4 README table separator rows with off-by-one dash counts (L235,
    L247, L375, L436). All 22 separators now match header-width+2.


8.1.26 - 2026-04-13
-------------------

  - Gaming Reference intro: removed incorrect DOSBox-X from default-configs
    list (trixie-only; bookworm skips the write).


8.1.25 - 2026-04-13
-------------------

  - README Gaming Reference condensed (-48 lines): RetroArch CRT shaders,
    Run-Ahead+Preemptive merged into Latency Reduction, x86 Translation
    tightened, Game Launcher CPU part-IDs removed (duplicated from script),
    GOG/Cloud Gaming tables merged.


8.1.24 - 2026-04-13
-------------------

  - README Design table: marker notation corrected to `ry-crostini:VERSION`
    with note that comment syntax is file-format-appropriate (`//`, `<!--
    -->`, `#`).
  - README x86 Translation: documented third `run-x86` dispatch path
    (unrecognized ELF -> exits 2).


8.1.23 - 2026-04-13
-------------------

  - Step 2 trixie elif: renames leftover `bookworm-backports.list` to
    `.pre-trixie` before the rewrite loop. Loop skips `*backports*` files, so
    the bookworm list was silently surviving the upgrade and pinning bookworm
    packages on a trixie host.
  - Step 11 `pactl info` probe wrapped in `timeout 5` to match the other 9
    timeouted probes.
  - Step 2: dropped dead `${_cur_codename:-unknown}` fallback (validation at
    L1201-1206 already dies on empty/malformed).
  - Header sudo-call count corrected ~69 -> ~60.
  - profile.d parallel-make: hardened with `${_ry_nproc:-2}` defaults and
    `2>/dev/null` on the test.
  - `check_config` renamed to `check_file` (already used for systemd units,
    soundfont blob, three wrappers). 27 callsites + def + docstring updated.
  - Three `find ... -printf '.' | wc -c` idioms replaced with `find ... | wc
    -l` (steps 1, 6, 11).
  - Step 8 `adwaita-icon-theme` comment rewritten to disambiguate "removed in
    trixie".
  - README marker-file count corrected 9 -> 12 files (predated v8.1.22 marker
    additions).
  - README run-game big-core part-ID list expanded to 11 entries (matches
    v8.1.17 regex broadening).
  - README footer copyright year aligned to LICENSE (2026).


8.1.22 - 2026-04-13
-------------------

  - Step 1: new sub-step adds `$USER` to `input` group via `usermod -aG`.
    Idempotent (`id -nG` check). Without this, gamepad/joystick devices return
    EACCES and RetroArch/DOSBox-X silently fall back to keyboard-only.
  - Step 3: added `bind9-host` and `iputils-ping` to CORE_PKGS (default
    Crostini ships neither; troubleshooting docs assume both).
  - Step 3 earlyoom: `-s 10` -> `-s 100` (disable swap-based kill path;
    appropriate for 4 GB + zram); `-r 3600` removed.
  - Step 5: pre-creates `~/.cache/mesa_shader_cache` after writing gpu.conf.
    Eliminates concurrent-launch race between RetroArch and DOSBox-X on cold
    start.
  - Step 2 APT 90parallel: `Pipeline-Depth` 0 -> 5; added version marker;
    self-heal on bump.
  - Step 9 journald: added `SystemMaxUse=50M` / `SystemMaxFileSize=10M` as
    defense-in-depth (currently unreachable under `Storage=volatile`).
  - Step 9 profile.d: self-heal on bump; new parallel-make block exports
    `MAKEFLAGS="-j${_ry_nproc}"` with `min(nproc, 4)` cap (4 GB OOM
    protection).
  - Comment trim pass (15 multi-line blocks -> single lines, -59 lines).
    Skipped script header, three wrapper headers, `_gpu_conf_content()`
    virtio_gpu explainer, profile.d heredoc body.
  - README ToC converted to GitHub-rendered ordered list with nested bullets
    under Gaming Reference.


8.1.21 - 2026-04-09
-------------------

  - Step 6: restarts pipewire/pipewire-pulse/wireplumber after audio config
    writes, gated on `_audio_config_changed`. Without this, daemons kept
    pre-install config until terminal restart (written != effective).
  - Step 11: GTK theme / Xft DPI / Font readback lines relabeled
    `(configured)` to signal file content vs runtime state.
  - Step 11: added `Xft DPI (live)` cross-check via `xrdb -query`. Three
    states: match ([ok]), differ ([!] + remediation), absent ([!] + `xrdb
    -merge` hint).


8.1.20 - 2026-04-09
-------------------

  - `_gpu_conf_content()`: `MESA_LOADER_DRIVER_OVERRIDE=virgl` ->
    `=virtio_gpu`. Fix for silent software-rendering bug present since v4.7.8
    -- Mesa DRI loader matches `<n>_dri.so` filename, not Gallium driver name.
    Loadable module is `virtio_gpu_dri.so`, not `virgl_dri.so`. Auto-rewritten
    via existing version marker; restores hardware acceleration on all
    affected systems.
  - Step 11 GPU verify: sources `~/.config/environment.d/gpu.conf` into
    subshell before `glxinfo`/`vulkaninfo`. Manual KEY=VALUE parser (no `set
    -a; source`) to avoid arbitrary execution. Now validates configured state,
    not ambient shell.
  - Comment block above `MESA_LOADER_DRIVER_OVERRIDE` rewritten to document
    the loader-vs-Gallium distinction.
  - Step 11 Zink warning updated to match new env var value.


8.1.19 - 2026-04-09
-------------------

  - Step 11 GPU verify: software rendering no longer passes silently. Replaced
    render-node-existence proxy with explicit case on Mesa renderer string
    (virgl [ok], Zink [!], llvmpipe/softpipe/swrast/Software [x] +
    remediation, empty [!], unknown ?).
  - Step 11 Vulkan: lavapipe (`deviceName=llvmpipe`) and SwiftShader demoted
    from [ok] to [!] "(software)".
  - Step 11 PipeWire-pulse: now requires both `.service` and `.socket` active
    for [ok] (catches crashed daemon behind listening socket).
  - Step 11 earlyoom: removed in-verify auto-restart side effect. Inactive
    earlyoom is now [x] with status hint.
  - Step 11 WirePlumber version regex: anchored on
    `libwireplumber|^wireplumber` before the version triple extraction.
  - Step 11 apt-daily.timer: replaced `is-enabled &>/dev/null` with exact `==
    "enabled"` match.


8.1.18 - 2026-04-09
-------------------

  - Sommelier detection fixed on aarch64 Crostini. Steps 1, 11, 13 used `pgrep
    -x sommelier`, but on ARM the kernel comm is `ld-linux-aarch6`
    (TASK_COMM_LEN=16) because sommelier is exec'd via the loader. All three
    sites now use `systemctl --user list-units 'sommelier@*.service'` /
    `is-active`. x86_64 unaffected.


8.1.17 - 2026-04-08
-------------------

  - `_write_file_impl` / `write_file_sudo`: dead post-mktemp `[[ -L "$tmp" ]]`
    check replaced with meaningful pre-mktemp `[[ -L "$dest" ]]` (refuses to
    clobber destination symlink).
  - Step 2a: `bookworm-backports.list` switched http -> https for parity with
    existing preflight.
  - Step 10 run-game big-core part-ID detection broadened from A76+Kryo Gold
    to A77/A78/X1/A710/X2/A715/X3/A720/X4 (10 IDs total).
  - README Gaming Reference: non-free enable command rewritten as deb822-aware
    idempotent form with `(^| )non-free( |$)` boundaries (distinguishes from
    `non-free-firmware`).


8.1.16 - 2026-04-08
-------------------

  - Step 10 wrapper marker idempotency fixed: v8.1.15 sed produced
    `ry-crostini:v8.1.15` while grep guard searched for `ry-crostini:8.1.15`.
    Split into `@@VERSION@@` (marker, no prefix) and `@@VTAG@@` (--version
    output).
  - Step 2 cros.list backup: replaced `cp ... || true` with explicit
    if/elif/warn (no longer swallows cp failure).
  - Step 2 backup `cp` calls: added `--no-dereference --preserve=all` for
    parity with `_write_file_impl` symlink-refusal hardening.
  - Step 3: `7zip` codename-gated (bookworm: p7zip-full; trixie: 7zip 24.x).
    Eliminates noisy WARN on bookworm.
  - Step 9 locale: post-verifies `locale -a | grep -q '^en_US\.utf8$'`.
  - Step 13 sommelier restart: replaced fixed `sleep 1` with 0.2s x 25 poll
    (5s ceiling).
  - Script header and step-13 comment re-wrapped after v8.1.15 collapse
    regression.
  - run-game nice/ionice probe comment: documents shared CAP_SYS_NICE.


8.1.15 - 2026-04-08
-------------------

  - Step 2e: replaced broken `apt modernize-sources --help &>/dev/null` probe
    with `dpkg --compare-versions ge 2.9~`.
  - run-x86, gog-extract, run-game: added `# ry-crostini:VERSION` markers and
    grep-gated rewrite. (Shipped broken -- see v8.1.16.)
  - `--reset` lock-dir cleanup deferred until after y/N confirmation.
  - Step 2 trixie rewrites: first-backup-wins guards on sources.list,
    cros.list, `*.sources`/`*.list` loop.
  - `_strip_log_ansi` sed pipeline: added DCS handler ahead of catch-all.
  - Comment trim pass: all multi-line prose blocks collapsed to single lines
    (-105 lines, 3025 -> 2920). Shellcheck directives and version markers
    preserved.


8.1.14 - 2026-04-08
-------------------

  - Step 11/12: `set_checkpoint` calls gated on `_verify_fail==0`. Fixes false
    COMPLETE banner after step-11 failures.
  - `_progress_resize` / `_progress_cleanup`: added `# shellcheck
    disable=SC2317,SC2329`.
  - Step 13 environment.d parser consolidated from two passes into one.


8.1.13 - 2026-04-08
-------------------

  - README condensed 689 -> 561 lines (Troubleshooting collapsed, Quick Start
    tightened, Trixie Upgrade table trimmed, Usage pared, Gaming subsections
    folded).


8.1.12 - 2026-04-08
-------------------

  - README "What's new" callout removed (redundant with changelog); restored
    inline `[changelog](CHANGELOG.md)` link.


8.1.11 - 2026-04-08
-------------------

  - README "First Run vs. Re-run" section removed (redundant with Design ->
    Safety table).
  - Confirmed Uninstall/Rollback in 7-row footprint form.


8.1.10 - 2026-04-08
-------------------

  - README rewritten: Troubleshooting (8 named failure modes),
    Uninstall/Rollback footprint table, Logs subsection, "What's new" callout,
    arch/platform badges, motivation, expanded Quick Start. Documented
    `--force`, run-game env exports, mode 600 attribution.


8.1.9 - 2026-04-08
------------------

  - Sudo keepalive: `fuser` lock probe replaced with `pgrep -x apt-get || apt
    || dpkg`. fuser silently false-negatived on containers without psmisc,
    aborting keepalive after ~15 min on fresh `--upgrade-trixie`.
  - Log file creation: `touch + chmod 600` -> `( umask 077; : > "$LOG_FILE"
    )`.
  - `PIPE` dropped from signal trap set.
  - Unconditional cros-* stale-hold sweep added before step 1.
  - Step 2: "all holds released" log path branches on `$IS_BOOKWORM`.
  - Step 3 earlyoom: dropped unnecessary sudo on `grep -Eq`.
  - Step 10/11 inline version probes raised 3s -> 5s.
  - Step 8: gnome-disk-utility switched to `install_pkgs_best_effort`.
  - Step 11 earlyoom auto-restart routed through `run()`.
  - Step 8/9: `run mkdir -p` -> plain `mkdir -p ... 2>>"$LOG_FILE"`.
  - Step 2 trixie rewrites: gained `\<...\>` word-boundary anchors.
  - Step 13 `import-environment` errors routed to log + warn.


8.1.8 - 2026-04-08
------------------

  - Step 2: VERSION_CODENAME empty-check hoisted above `--upgrade-trixie`
    branch (prior guard didn't fire on `--from-step=2`).
  - Step 2 trixie suite-rewrite loop: skips `*backports*` files.
  - Step 3: added `psmisc` to CORE_PKGS.
  - Steps 1/6/11: mic capture detection -> `_has_capture_dev` helper.
  - Step 13 environment.d parser: blank-line check matches `^[[:space:]]*$`;
    single-quote stripping added.
  - Step 10 run-game CPU-part grep anchored to `^CPU part[[:space:]]*:`.
  - `check_tool` version-probe timeout 3s -> 5s.


8.1.7 - 2026-04-07
------------------

  - Step 10 run-x86 arch fallback: exits 2 with clear message instead of
    silently exec'ing box64 on non-x86_64 input.
  - Step 10 gog-extract: makeself marker check broadened for >=2.5 patterns.
  - Step 13 import-environment: scoped to explicit keys parsed from
    environment.d (no longer leaks script-internal vars).
  - Step 13 sommelier restart: enumerates active instances via `list-units`
    instead of hardcoded `@0`.
  - Step 9 apt-daily-upgrade.timer: masked instead of disabled.
  - Step 5 + 11 glxinfo parse collapsed to single awk pass.
  - Step 7 `xrdb -merge` gated on `[[ -n "$DISPLAY" ]]`.
  - Step 9 locale.gen sed broadened to `^#[[:space:]]*`.
  - Step 9 timer existence probe -> `systemctl cat &>/dev/null`.
  - Step 10 box64 install gated on `apt-cache policy` candidate probe.
  - Step 10 .box64rc: `BOX64_DYNACACHE` 2 -> 1 for fresh-install correctness.
  - Step 11: dropped unnecessary sudo on grep of `/etc/default/earlyoom`;
    silenced last SC2031 false positive.
  - Step 2 apt modernize-sources probe via `--help &>/dev/null` (later
    corrected v8.1.15).
  - Cached `command -v fdfind/batcat`; renamed `_had_nullglob` ->
    `_nullglob_was_set`.


8.1.6 - 2026-04-07
------------------

  - Step 11 Vulkan parse: grep `deviceName` instead of `GPU name`. Previously
    reported Vulkan unavailable on working systems.
  - Step 11 RetroArch threaded check: warns on missing-line case.
  - Step 11 WirePlumber version probe added; warns on < 0.5 (JSON config
    silently ignored).
  - Step 11 apt-daily.timer complementary check added.
  - Step 11 earlyoom `--prefer` regex re-validated at verify time.


8.1.5 - 2026-04-07
------------------

  - Removed `--dry-run` mode entirely (flag, global, parser case, usage row,
    README rows, every branch). Step 1a arch mismatch now unconditional die.
    -121 lines (2983 -> 2862). Breaking change.


8.1.4 - 2026-04-07
------------------

  - Comment cleanup pass: multi-line blocks joined to single lines
    (labeled-field blocks preserved); trailing inline comments hoisted. -47
    lines.
  - Removed dead `--skip-trixie` no-op handler.
  - Cleared stale historical references in `_tee_log` filter, step 2 hard-stop
    warn, README `--upgrade-trixie` row.


8.1.3 - 2026-04-07
------------------

  - cleanup() no longer calls `wait` on disowned sudo keepalive PID.
  - Old-log rotation also sweeps orphaned `_strip_log_ansi` tmpfiles via
    second find.
  - retroarch.cfg, scummvm.ini, dosbox-x.conf, .box64rc now write at mode 644
    via `write_file`. Removed unused `write_file_private` helper.
  - README System table corrected 6 -> 7 files.


8.1.2 - 2026-04-07
------------------

  - Step 13 environment.d live-reload no longer corrupts values with shell
    metacharacters. Replaced `set -a; . "$f"; set +a` with explicit per-line
    KEY=VALUE parser (was splitting `QT_QPA_PLATFORM=wayland;xcb` at the `;`).
  - Removed unused `SKIP_TRIXIE` global.


8.1.1 - 2026-04-07
------------------

  - Step 3 earlyoom write: no longer corrupts `--prefer` regex (sed delimiter
    `|` collided with regex `|`). Replaced sed template with printf +
    interpolation; validates with `grep -Eq`.
  - Step 2a bookworm-backports `.list` -> `write_file_sudo`.
  - Step 11 silent earlyoom auto-restart: stderr to log + warn on failure.
  - run-game core-affinity parser: validates `_big_cores` against
    `^[0-9]+(,[0-9]+)*$` before passing to taskset.
  - Old log rotation gated on `! $DRY_RUN`.
  - README System/User generated-files tables document bookworm deltas.


8.1.0 - 2026-04-07
------------------

  - Bookworm becomes primary target. Script stays on current codename by
    default; enables `bookworm-backports` for pipewire 1.4 / wireplumber 0.5.
    `bookworm`->`trixie` rewrite is opt-in via `--upgrade-trixie`. Bookworm
    gating added in steps 2/3/6/8/10/11/13.
  - `_did_trixie_rewrite` gate: step 2 hard-stop only fires when sources were
    genuinely rewritten.


Older history archived. Idempotent atomic writes, checkpoint resume, parallel
verification, `~/ry-crostini-YYYYMMDD-HHMMSS.log` (mode 600, rotated after 7
days).
