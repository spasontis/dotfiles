# dotfiles

Personal configuration files for development environment.

## Contents

| Tool | Config | Location on system |
|------|--------|--------------------|
| tmux | `tmux/.tmux.conf` | `~/.tmux.conf` |
| Alacritty | `alacritty/alacritty.toml` | `~/.config/alacritty/alacritty.toml` (macOS/Linux/WSL) / `%APPDATA%\alacritty\alacritty.toml` (Windows) |
| zsh | `shell/zshrc` | `~/.zshrc` |
| zsh, every shell incl. SSH commands | `shell/zshenv` | `~/.zshenv` |
| macOS: .xlsx downloads without quarantine | `macos/xlsx-unquarantine.*` | `~/Library/LaunchAgents/dotfiles.xlsx-unquarantine.plist`, `~/Applications/XlsxUnquarantine.app` |

## Layout

Every config is a shared base plus one per-OS profile:

```
tmux/.tmux.conf          alacritty/alacritty.toml     shell/zshrc
tmux/os/macos.conf       alacritty/os/macos.toml      shell/os/macos.zsh
tmux/os/linux.conf       alacritty/os/linux.toml      shell/os/linux.zsh
tmux/os/wsl.conf         alacritty/os/wsl.toml        shell/os/wsl.zsh

tmux/ru-layout.sh        alacritty/ru-layout.toml     — keyboard layout,
                                                        shared by every OS
```

Keyboard layout is deliberately **not** part of that split: ЙЦУКЕН is not a
kind of machine, so the RU twins of every binding live in the shared
`ru-layout.*` files — see [the rule](#keyboard-layout-the-rule).

The split is by **operating system**, and only things that genuinely differ
per OS live in the profiles: which command reaches the system clipboard
(`pbcopy` / `wl-copy` / `xclip` / `clip.exe`), OS-only `PATH` entries, and
keyboard quirks caused by how that platform delivers keys. Everything else —
prefix, splits, resize, plugins, and the whole clipboard *mechanism* — stays
in the base, identical everywhere.

Detection is automatic and runs on every config load (including tmux
`prefix r`), so there is no per-machine setup step. **WSL is checked before
plain Linux**, because WSL is Linux too and would otherwise match its branch:

| Profile | Test |
|---------|------|
| macos | `uname -s` = `Darwin` |
| wsl | `microsoft` in `/proc/version` |
| linux | `uname -s` = `Linux` and not WSL |

Alacritty has no runtime conditionals, so `alacritty/os/current.toml` is a
local, untracked symlink pointed at the right profile by
`alacritty/select-device.sh` (same three-way test); the base imports that
fixed path.

There is deliberately **no `remote` profile.** Being on a server reached over
SSH is not a kind of machine, it is the absence of a clipboard tool — and
that is detected directly: `tmux/os/linux.conf` picks `wl-copy` or `xclip` if
either exists, and if neither does it leaves `copy-command` empty on purpose,
so copies still fill tmux's own buffer and travel outward over OSC 52
(`set-clipboard on`, in the base). One `if-shell` instead of a whole profile.

## Apply

**tmux:**
```bash
ln -sf ~/dotfiles/tmux/.tmux.conf ~/.tmux.conf
```
Requires [TPM](https://github.com/tmux-plugins/tpm) at `~/.tmux/plugins/tpm` for
the plugins listed in the config (`tmux-sensible`, `tmux-resurrect`,
`tmux-continuum`) to load — without it the config still applies, TPM just
won't run.

**zsh:**
```bash
ln -sf ~/dotfiles/shell/zshrc ~/.zshrc
ln -sf ~/dotfiles/shell/zshenv ~/.zshenv
```

**bash** (`~/.bashrc` is not linked — it stays the distro's file, one line
is appended):
```bash
echo '[ -f ~/dotfiles/shell/aliases.sh ] && . ~/dotfiles/shell/aliases.sh' >> ~/.bashrc
```
`shell/aliases.sh` is shared by bash and zsh (zsh sources it from
`shell/zshrc`). It makes bare `tmux` attach to session `main`, creating it if
missing, instead of starting a new unnamed session on every launch; `tmux`
with arguments is passed through unchanged.

**Opening links on WSL.** WSL has no `xdg-open` or `wslview`, so a link clicked
in Claude Code inside tmux highlights and opens nothing. The script hands it to
`explorer.exe`:
```bash
ln -sf ~/dotfiles/shell/os/wsl-open.sh ~/.local/bin/xdg-open
```

**`protocol` on PATH** (macOS and Linux). `bin/protocol` finds its root from its
own path, so a plain symlink to it breaks; the wrapper calls it by full path:
```bash
ln -sf ~/dotfiles/shell/protocol.sh ~/.local/bin/protocol
```

**One git-remote-gcrypt call per repository at a time** (macOS and Linux;
needs `git-remote-gcrypt` and `perl`). gcrypt 1.5 keeps the remote's working
tree in a single shared ref and deletes it at the end of every fetch and push;
two overlapping calls make the second push a tree without the older packs.
gcrypt also always pushes with force, so a fast-forward check in a `pre-push`
hook holds only while pushes do not overlap. The wrapper takes `flock` on
`gcrypt.lock` in the repository's git directory, waits up to `GCRYPT_LOCK_WAIT`
seconds (300 by default), then runs the real gcrypt found further down `PATH`.
`~/.local/bin` has to come before Homebrew and `/usr/bin` in `PATH`:
```bash
ln -sf ~/dotfiles/shell/git-remote-gcrypt.sh ~/.local/bin/git-remote-gcrypt
```

**Claude Code status line** (two lines: conversation topic, git branch, context used;
then user@host, path, model; needs `jq`). Inside tmux the topic and context
move to a header above the pane (`pane-border-format` in `tmux/.tmux.conf`),
and the status line shrinks to one: branch, user@host, path, model. Colours of
the tmux status bar and this header come from `tmux/themes/` (green, dark-green, purple, indigo),
chosen by the `source-file` line in `tmux/.tmux.conf`:
```bash
ln -sf ~/dotfiles/claude/statusline-command.sh ~/.claude/statusline-command.sh
```
`~/.claude/settings.json` points `statusLine.command` at
`bash ~/.claude/statusline-command.sh`. The topic is the `/rename` name, else
the latest `ai-title` record of the session transcript.

**Claude Code closed-vault guard.** The agent rules, hooks and the session
transcripts (`~/.claude/projects`, `file-history`, `jobs`, `paste-cache`,
`history.jsonl`) live in the Keyer vault `work`; with the vault closed those
links dangle and Claude Code would carry on without rules or hooks. The guard
sits outside the vault and refuses every prompt and tool call with exit 2
until the vault is open; the only command it lets through is
`keyer open work [--if-closed]`. `PROTOCOL_DIR` overrides the checked path for
a test without closing the vault.
```bash
ln -sf ~/dotfiles/claude/vault-guard.sh ~/.claude/vault-guard.sh
```
In `~/.claude/settings.json` it is the first hook of `UserPromptSubmit`,
`SessionStart` and `PreToolUse` (matcher `*`):
`bash ~/.claude/vault-guard.sh`.

**Claude Code state in tmux window names.** The window name in the tmux
status bar is coloured by the Claude Code conversations in its panes: red when
any of them waits for a decision, yellow while one works, green when the turn
is over and it waits for the next prompt. Claude Code hooks call
`claude/tmux-state.sh <state>`, which sets the pane option `@claude_state`
(one `tmux set` per event, the agent does nothing); `window-status-format` in
`tmux/.tmux.conf` reads it across the window's panes and ignores panes whose
process is no longer Claude.
```bash
ln -sf ~/dotfiles/claude/tmux-state.sh ~/.claude/tmux-state.sh
```
Hooks in `~/.claude/settings.json`, each `sh ~/.claude/tmux-state.sh <state>`
with `timeout` 5:

| Event (matcher) | State |
|---|---|
| `SessionStart`, `SessionEnd` | `clear` (option removed) |
| `UserPromptSubmit`, `PostToolUse` (`*`), `PostToolUseFailure` (`*`) | `busy`, yellow |
| `PermissionRequest` (`*`), `PreToolUse` (`AskUserQuestion\|ExitPlanMode`), `Notification` (`permission_prompt\|elicitation_dialog`), `StopFailure` | `ask`, red |
| `Stop` | `done`, green |
| `Notification` (`idle_prompt`) | `idle`: `done` only if the pane is `busy` or `ask`, otherwise nothing |

`idle_prompt` also fires after `/clear` and in a fresh session, so with a plain
`done` an empty Claude pane turned green a minute after `/clear`; `idle` only
finishes a turn that was actually running (checked 09.12.2026).

Checked 09.12.2026 on Claude Code 2.1.322, tmux 3.7: hooks added to
`settings.json` apply to running sessions without restart. Not checked: an
interrupt by Esc fires no `Stop`, so the window stays yellow until the
`idle_prompt` notification; after a permission is granted the window stays
red until the tool finishes (no event for the grant itself).

**Alacritty (macOS/Linux/WSL):**
```bash
ln -sf ~/dotfiles/alacritty/alacritty.toml ~/.config/alacritty/alacritty.toml
~/dotfiles/alacritty/select-device.sh
```
`select-device.sh` is idempotent — safe to re-run any time (e.g. after moving
the dotfiles checkout to a new machine or restoring a snapshot) to re-point
`os/current.toml` at the right profile. Machines set up before the
`devices/` → `os/` rename **must re-run it once**: the old
`devices/current.toml` symlink is no longer imported.

**Alacritty (Windows, run from WSL):**
```bash
~/dotfiles/alacritty/build-windows.sh
```
A plain copy of the base config is **not** enough since the per-OS split: on
Windows Alacritty is a Windows program and resolves `~` against the Windows
home (`C:\Users\<name>`), where this checkout does not exist, so both imports
dangle and neither the RU layout table nor the OS profile ever loads — with no
error anywhere. Alacritty has no second search path and no runtime
conditionals to work around that, so the script flattens the three files —
base without its `import` block, then one `[keyboard]` section with the RU
twins followed by the OS profile — into a single generated
`%APPDATA%\alacritty\alacritty.toml`. Re-run it after editing any of the
three; it takes a profile name as an optional argument (`wsl` by default) and
backs up a hand-written config once before replacing it.

## Keybindings

tmux prefix is `Ctrl+a` (not the tmux default `Ctrl+b`).

| Action | Key | RU (ЙЦУКЕН) |
|--------|-----|------------------------|
| Split horizontal | prefix `\` | — (same char on both layouts) |
| Split vertical | prefix `-` | — (same char on both layouts) |
| Resize down/up/right/left | prefix `j`/`k`/`l`/`h` | `о`/`л`/`д`/`р` |
| Zoom pane | prefix `m` | `ь` |
| New session (asks for a name) | prefix `N` | — |
| Begin selection (copy-mode) | `v` | `м` |
| Copy selection (copy-mode) | `y` | `н` |
| Push tmux buffer to system clipboard | prefix `Ctrl+c` | — |
| Paste system clipboard into pane | prefix `Ctrl+v` | — |
| Broadcast `/clear` to every Claude Code pane in the window | prefix `B` | — |
| Select the Claude Code input line (copies on select) | prefix `a` | `ф` |
| Switch the layout of the typed input (`ghbdtn` ⇄ `привет`) | prefix `Tab` | — (same key on both layouts) |
| Reset stuck bracketed-paste mode | prefix `P` | — |

The RU column is not maintained by hand — see the rule below.

## Keyboard layout (the rule)

**Every binding must work under both layouts, EN and ЙЦУКЕН. A change that
adds or moves a binding is not finished until its RU twin works too.** Nobody
should have to switch the layout to press a key, and no binding may fail
silently because the layout was Russian at that moment.

Why it breaks: neither tmux nor Alacritty sees a *key*, both see the
**character the layout produced**. Under ЙЦУКЕН the physical `V` sends `м`,
so a binding written for `V` matches nothing at all and the keypress does
nothing — no error, no beep. Alacritty additionally builds control codes out
of the Latin letter, so `Ctrl+A`, `Ctrl+C`, `Ctrl+V` produce no control byte
under a Cyrillic layout either, and neither tmux's prefix nor `Ctrl+C` reaches
the program.

The layout is **not a property of the machine**, so none of this belongs in
`os/*` — it is the same on macOS, Linux and WSL. Three places cover it:

| Layer | File | What it does |
|-------|------|--------------|
| tmux | `tmux/ru-layout.sh` | Mirrors **every** letter binding of the `prefix` and `copy-mode-vi` tables into ЙЦУКЕН. Run from the end of `.tmux.conf` on every config load, including prefix `r`. |
| Alacritty, `Ctrl`+letter | `alacritty/ru-layout.toml` | Sends the control code the Latin twin would send (`Ctrl+ф` → `\u0001`, i.e. `Ctrl+A`). Imported by the base config before the OS profile. |
| Alacritty, copy/paste gesture | `alacritty/os/*.toml` | The gesture itself differs per OS, so the RU twin lives next to it: `Cmd+С`/`Cmd+М` and `Ctrl+Shift+С`/`Ctrl+Shift+М` on macOS, `Ctrl+Shift+С`/`М` on Linux. |

The tmux side is a script and not a hand-written list on purpose: a list goes
stale silently, and you only find out when your hand misses under the Russian
layout. The script reads the bindings back out of tmux, so new bindings — and
tmux's own defaults (prefix `c`, `d`, `n`, `p`, `x`, `z`, `[`, `]`, …) — are
covered the moment they exist. **When you add a tmux binding you do nothing.**

When you add an *Alacritty* binding you add the RU twin by hand, in the same
file, in the same commit. Two traps there:

- `os/wsl.toml` binds copy/paste by raw scancode (`46`/`47`), which is already
  layout-independent, and disables Alacritty's named `"C"`/`"V"` defaults
  (`action = "None"`) so they don't fire twice. **Do not add Cyrillic twins
  there** — the scancode binding and a character binding would both match the
  same keypress and paste twice.
- Some keys have no RU twin at all: `$`, `?`, `{`, `}` do not exist on ЙЦУКЕН,
  and `,` `.` are the same character in both layouts, so a Cyrillic duplicate
  for them would override an EN binding instead of adding one.

One gap is left open knowingly: `Alt`+letter (zsh's `Alt+f`/`Alt+b`/`Alt+d`
word motions) has no RU twin. Nothing here binds `Alt`, and on macOS
Alacritty leaves `Option` to typing special characters (`option_as_alt` is
unset), so those sequences are not produced there in the first place. If
`Alt`+letter ever gets bound, it needs the same treatment as `Ctrl`+letter in
`ru-layout.toml` — the escape prefix plus the Latin letter.

History: the RU duplicates used to sit in `tmux/os/wsl.conf` under the note
"other machines don't need them", and `os/macos.toml` claimed that
`Control|Shift` keeps the Latin letter on macOS. Both were wrong and both cost
a debugging session on 18.09.2026 — the symptom was "can't paste into Claude
Code", and the paste path itself turned out to be healthy end to end.

## Bracketed paste

A terminal wraps pasted text in `ESC[200~` … `ESC[201~` so the receiving
program can tell a paste from typing. A program opts in by emitting
`ESC[?2004h`, and the markers only make sense to one that did. When they
reach a program that did not, the `ESC` is swallowed as an Escape keypress
and the rest lands in the input as literal text — a stray `[200~` at the
start of whatever you pasted.

Two things here guard against that:

`default-terminal` is `tmux-256color`, not `screen-256color`. The latter's
terminfo describes neither bracketed paste (`BE`/`BD`) nor italics (`sitm`),
so a program that checks terminfo before opting in never does, and every
paste the outer terminal wrapped arrives as garbage. `tmux-256color` is
picked only if `infocmp` finds it locally, because `TERM` travels over ssh
and a host with older ncurses would report a terminal it cannot describe.
Note that the setting applies to *new* panes — existing ones keep the `TERM`
they were started with.

The `Ctrl+v` paste bindings pass `-p`, which wraps the text only when the
program in the pane has asked for bracketed paste. Without it a multi-line
paste arrives as bare newlines, and a TUI that reads those as submissions —
Claude Code does — sends the text as several separate messages.

That leaves the case no config can prevent: a TUI that enables the mode and
is killed before it can disable it leaves the terminal wrapping pastes for
whatever runs next. prefix `P` clears that without restarting the pane.

## Clipboard

The goal is one gesture everywhere: **select with the mouse, paste anywhere.**
Four pieces make that work, and only the first is per-OS.

1. `copy-command` — set in the OS profile, the single place that knows how to
   reach the system clipboard. `copy-pipe-and-cancel` in the base is used
   *without* an argument, so it picks that command up and fills both the tmux
   buffer and the system clipboard at once.
2. `set-clipboard on` — accepts OSC 52 from applications inside a pane (vim,
   Claude Code) and forwards it out to the terminal. On a host with no
   clipboard tool of its own this is the only way out, which is why it sits in
   the base rather than a profile.
3. Mouse drag, double-click and triple-click are re-bound in the root table
   without tmux's default `#{mouse_any_flag}` branch. By default tmux hands
   the whole drag to any application that asked for the mouse (vim, htop,
   mc), so a plain selection inside such a pane never reaches tmux and copies
   nothing. Clicks and the wheel are deliberately left to the application —
   taking those breaks its UI and scrolling. Claude Code is the one exception
   and keeps its drags; see *Claude Code in fullscreen mode* below.
4. `Ctrl+V` in zsh pastes the system clipboard. zsh binds `Ctrl+V` to
   `quoted-insert` by default, which looks like nothing happening; literal
   input moves to `Ctrl+Q`.

One case stays manual on purpose: tmux only forwards an application's OSC 52
outward from a **visible** pane of an attached session. Something copied by an
app in a background window lands in tmux's own buffer and nowhere else —
prefix `Ctrl+c` pushes it to the system clipboard.

## Claude Code in fullscreen mode

Checked 18.09.2026 against Claude Code 2.1.276.

`"tui": "fullscreen"` in `~/.claude/settings.json` (`/tui default` switches
back, `/config` toggles it) makes Claude Code draw on the **alternate
screen**. Two consequences, both of which look like "copying out of Claude
Code is broken":

- tmux keeps no history for an alternate-screen pane: `#{history_size}` is
  1–6 lines against a 50000 limit. Copy mode, `capture-pane` and history
  search see the current screen and nothing else; whatever scrolled away does
  not exist as far as tmux is concerned. The wheel goes to the application in
  any case — `#{alternate_on}` is part of tmux's default `WheelUpPane`.
- Claude Code in this mode brings its **own** scrollback, its own mouse
  selection, and copy-on-select (setting `copyOnSelect`, on by default). It
  writes the result through three paths at once: the native tool (`pbcopy`
  here), `tmux load-buffer -w`, and OSC 52. The first one does not depend on
  tmux forwarding anything, so this also works from a background pane — the
  manual `prefix Ctrl+c` case above does not apply to it.

So the rule in item 3 is inverted for these panes: taking their drags swaps a
working selection that has scrollback for a copy mode that has none, and
swallows the double-click that expands a collapsed tool result. The base
config therefore hands drag and double/triple click back to panes that are on
the alternate screen *and* whose `#{pane_current_command}` is `claude` or
looks like a version number (`2_1_276` — the native installer runs the binary
straight out of `~/.local/share/claude/versions/<version>`, so the process is
named after it). The `#{alternate_on}` half of that test matters: under
`/tui default` Claude Code draws on the normal screen, everything lands in
tmux's history, and selection should stay with tmux like everywhere else.

Not verified by hand: the gesture itself. The change follows from the
configuration and from the strings in the binary, not from a mouse.

Two keyboard routes bypass all of the above: `/copy [N]` copies the Nth
assistant message from the end (`copyFullResponse` decides full text versus
code blocks only), and `/export` copies or writes out the whole conversation.

### Selecting the input line — prefix `a`

Those two routes cover what has already been said; `prefix a` covers the text
still being typed. It selects the input text and nothing else — no frame
rules, no `❯` marker, no trailing padding — and the selection is Claude
Code's own: the same highlight a mouse drag leaves, and `copied N chars to
clipboard` on the right, since `copyOnSelect` is on by default.

That is why `tmux/claude-select-input.sh` never enters copy mode. Copy mode is
tmux's own layer over the pane: it paints the selection with `mode-style`
(yellow by default), it hands nothing to the clipboard until `y`, and in an
alternate-screen pane it has no history behind it. The script writes SGR mouse
events into the pane instead — press on the first character of the input, drag
and release at the right edge of its last line — and Claude Code does the
selecting. The right edge saves all column arithmetic: trailing spaces are
trimmed on Claude Code's side.

The pane has to be taking mouse input (`#{mouse_any_flag}`), or the sequences
would be printed into the input line as text. A pane that is not — `/tui
default`, another program, a Claude Code that has exited — gets a status-line
message and nothing else.

The input is found by shape, not by process name: the script takes the lowest
full-width `─` rule on the screen and the nearest rule above it, and the input
sits between them, however many lines it wraps to. The marker is `❯` followed
by a NO-BREAK SPACE (U+00A0) and is not an anchor on its own — the same marker
precedes every message already sent, higher up in the transcript. The text
starts in column 3: marker and no-break space take one cell each.

Checked 23.09.2026. The frame layout was read off a live 2.1.280 pane; the
search for it was run against live 2.1.278 and 2.1.280 screens, full and
empty, and against a zsh pane; the selection itself and the `copied N chars`
reply were run against a Claude Code pane started for the purpose, because a
live pane would have handed the test somebody else's clipboard and selection.

Limits, from the same run: input too long for the frame is selected only as
far as the frame shows it; a pane whose marker is not `❯` plus U+00A0 is left
untouched and says so on the status line, because an unknown marker means the
frame moved and the key stopped working; an empty input line is silent, there
being nothing to select. A wrapped input copies the way a mouse would copy it
— at the wrap a newline and the two-space indent stand in for the single
space, 102 characters against the 100 that were typed.

The key held `last-window` before: tmux-sensible binds the prefix without
`Ctrl` to it, and the prefix here is `C-a`. The binding therefore sits below
the tpm `run` line, or the plugin takes the key back on every config load.

### Switching the layout of what is typed — prefix `Tab`

`prefix Tab` retypes the input line in the other keyboard layout: `ghbdtn`
becomes `привет`, and pressing it again turns it back. `tmux/switch-layout.pl`
takes the direction from the text itself — whichever script has more letters
is the one being translated away, a tie goes to Cyrillic — and maps character
by character, punctuation included. The punctuation is not decoration:
`привет,` typed on a Latin layout reads `ghbdtn?`, because the ЙЦУКЕН comma
sits on the QWERTY `?` key. The shifted number row is in the table for the
same reason (`"`, `№`, `;`, `:`, `?` against `@`, `#`, `$`, `^`, `&`). Text
with no letters at all is left alone.

The replacement is deliberately blunt: `tmux/claude-switch-layout.sh` sends as
many `BSpace` as the pane is wide, then types the result back. Counting the
characters is unnecessary — backspace on an empty input does nothing, and one
screen line cannot hold more characters than the pane has columns. There is no
undo and none is needed: the table is symmetric both ways, so the second press
is the undo.

The key is `Tab` because it is the same key under both layouts — `ru-layout.sh`
mirrors letters only, and this is the one binding pressed exactly when the
layout is wrong. `prefix Tab` was bound to nothing.

**Only an input that fits one screen line is touched.** A wrapped one cannot
be read back off the screen: a wrap at a word boundary eats the space, a wrap
inside a long word eats nothing, and a newline typed by hand looks like
either — all three render identically. Returning the wrong text is worse than
returning none, so a wrapped input is left alone with a message on the status
line.

Checked 23.09.2026 against 2.1.280: `ghbdtn? rfr ltkf&` became `привет, как
дела?` and came back unchanged on the second press; digits alone were left
untouched; an empty input was silent; a two-line input was refused and kept.
Both scripts share `tmux/claude-input-box.sh`, which is where the frame is
found and the layout of the input line written down.

## .xlsx downloads without quarantine (macOS)

The browser marks every download with `com.apple.quarantine`, and macOS then
shows "Apple could not verify … is free of malware" on each `.xlsx` (the
default app for `.xlsx` here is GridCraft — notarized, the dialog appears
anyway). A launchd agent watches `~/Downloads` and strips the mark from
`*.xlsx` only: `.xlsx` cannot carry macros, `.xlsm` and every other type keep
the mark.

A plain `/bin/sh` launched by launchd is not allowed into `~/Downloads`
(privacy protection: the glob silently matches nothing, exit code 0). So the
script runs from a tiny AppleScript applet, which gets the "Downloads folder"
permission. Verified 02.12.2026 on the Mac Studio: a new quarantined `.xlsx`
in `~/Downloads` lost the mark within seconds, log in
`~/Library/Logs/xlsx-unquarantine.log`.

Install (macOS only):
```bash
mkdir -p ~/Applications
osacompile -o ~/Applications/XlsxUnquarantine.app ~/dotfiles/macos/xlsx-unquarantine.applescript
plutil -insert LSUIElement -bool true ~/Applications/XlsxUnquarantine.app/Contents/Info.plist
plutil -replace CFBundleIdentifier -string dotfiles.xlsx-unquarantine ~/Applications/XlsxUnquarantine.app/Contents/Info.plist
codesign -f -s - ~/Applications/XlsxUnquarantine.app
sed "s|HOME_DIR|$HOME|g" ~/dotfiles/macos/xlsx-unquarantine.plist > ~/Library/LaunchAgents/dotfiles.xlsx-unquarantine.plist
launchctl bootstrap gui/$(id -u) ~/Library/LaunchAgents/dotfiles.xlsx-unquarantine.plist
```
If macOS asks whether XlsxUnquarantine may access the Downloads folder — allow.
Rebuilding the applet changes its signature, and the permission may be asked again.

Remove:
```bash
launchctl bootout gui/$(id -u)/dotfiles.xlsx-unquarantine
rm ~/Library/LaunchAgents/dotfiles.xlsx-unquarantine.plist
rm -rf ~/Applications/XlsxUnquarantine.app
```
