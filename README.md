# ar

A fast terminal picker for resuming AI agent sessions (Claude Code, Codex, Pi) synced by
[Atuin](https://atuin.sh). Search every conversation, see where and when each one ran, and
pick up any session on any of your devices. Optionally, **agent-config** keeps your agents'
configs and skills the same on every device too.

## Needs

Runs on **macOS** and **Linux**, and on **Windows through WSL** (Windows' built-in Linux).

- Atuin 18.25 or newer, with threads turned on (`[threads] enabled = true` in `~/.atuin/config.toml`)
  and syncing between your devices
- [fzf](https://github.com/junegunn/fzf) 0.75+
- Python 3.9+ and `nc` with Unix socket support (`-U`)

The installer checks all of these and offers to install whatever is missing or too old. It asks
before each one:

| | macOS | Linux |
|---|---|---|
| Python, netcat | Come with macOS | apt, dnf, pacman, zypper or apk (uses `sudo`) |
| fzf | Homebrew | Homebrew if present, else the official release into `~/.local/bin` (distro packages are often too old) |
| Atuin | Homebrew | Homebrew if present, else Atuin's official installer |

Then it sets up Atuin itself, if it isn't ready for `ar` yet (`ar` needs session capture on and
Atuin's daemon running). You choose:

1. **Atuin's full setup** (`atuin setup`): what to capture, which agents to hook into, search
   keys, and where to sync (Atuin's cloud, off, or your own server). Best on a new install.
2. **Only what `ar` needs** (`atuin setup --only --threads --daemon`), leaving the rest of your
   Atuin settings alone. Best if you already use Atuin.
3. **Skip** for now. `ar` then tells you what to run when you open it.

If Atuin is already set up, this step is skipped. Change Atuin's settings any time with
`atuin setup`.

## Install

macOS and Linux, one line:

```sh
curl -fsSL https://github.com/SciaticHornet77/ar/releases/latest/download/install.sh | sh
```

It downloads the latest release, checks it against its published checksum, puts it in
`~/.local/share/atuin-ar`, and runs the setup: the checks above, Atuin's setup, `ar` for fish,
bash and zsh, and, if you say yes, agent-config (below). Every step that installs or changes
something asks first. Run the same line again any time to update; your options, device names
and Atuin data are kept. `~/.local/share/atuin-ar/VERSION` says which release you have, and
[Releases](https://github.com/SciaticHornet77/ar/releases) lists them all. To install a
particular one, use its own installer:
`curl -fsSL https://github.com/SciaticHornet77/ar/releases/download/v0.1.N/install.sh | sh`.

Or from a git checkout, over HTTPS or SSH (SSH needs your SSH key added to GitHub):

```sh
git clone https://github.com/SciaticHornet77/ar.git     # or: git clone git@github.com:SciaticHornet77/ar.git
cd ar && ./install.sh
```

A checkout updates with `git pull` (no need to run `./install.sh` again).

There's no program called `ar` on your PATH: that name belongs to the system's archive tool,
which compilers use, so `ar` is a shell alias (bash, zsh) or function (fish) instead.

Windows: `ar` needs Unix sockets and a Unix shell, so it runs inside WSL. In PowerShell run
`wsl --install` (once, then restart), open **Ubuntu** from the Start menu, and run the one-line
install there. Use `ar` from the Ubuntu tab in Windows Terminal.

Then name your devices in
`~/.config/atuin-ar/devices.json`. The key is the last 8 hex characters of each device's Atuin
host ID (shown as `@xxxxxxxx` until named):

```sh
python3 -c "import sqlite3,os;print(sqlite3.connect(os.path.expanduser('~/.atuin/data/meta.db')).execute(\"select value from meta where key='host_id'\").fetchone()[0][-8:])"
```

## Use

`ar` opens on **Home**: **AI sessions** and **Options**. Enter opens a section, Esc returns to
Home, q on Home quits, Ctrl+C quits anywhere. Options > Start in can open straight into a
section, and `ar <search>` always opens AI sessions with that search.

The same commands work through Atuin, which runs `atuin-<name>` from PATH:

| Command | Does |
|---|---|
| `atuin ar` | Same as `ar` |
| `atuin ai-sessions [search]` | Straight to AI sessions |
| `atuin ai-sessions sync` | Sync now (`atuin sync`) |
| `atuin agent-config [sync\|status\|resolve]` | agent-config (below) |

### AI sessions

Each session shows its title, agent and model, the device it started on, folder and branch,
when it was created and last used, size, what it was continued or forked from, and the last
reply. Enter resumes through `atuin resume`, so Atuin's sync catch-up and `[threads.resume]`
settings still apply.

| Key or input | Does |
|---|---|
| Typing | Live search across whole conversations and the row details |
| `"phrase"` | Words together, in order |
| `agent:` / `a:`, `m:`, `b:`, `dev:` / `d:` | Filter by agent, model, branch, device |
| Enter / Alt+Enter | Resume / choose agent, model and effort for this resume only |
| Ctrl+K | Fork: a copy to continue, the original stays as it is |
| Ctrl+Y | Copy the command Enter would run |
| Ctrl+O | Show the session's details |
| Ctrl+S / Ctrl+F / Ctrl+T | Sort / filter / options menus |
| Ctrl+D / Ctrl+H | Hide a session / show hidden sessions (hiding syncs between devices) |
| Ctrl+R / Ctrl+X | Reload / reset sort and filters |

Every key can be changed in Options > Shortcuts.

Each time it opens, `ar` pulls from sync in the background (`atuin sync`; Home shows
"↻ syncing…") and refreshes the list when that's done. So a session finished on another device
shows up as soon as that device has synced, without waiting for this device's sync timer.

If a session was continued on two devices separately, `ar` offers to continue from the other
device's latest version (switching in place when possible, otherwise forking), or to keep this
device's version.

Options (saved in `~/.config/atuin-ar/options.json`) cover which agent and model to resume in,
sync catch-up, time and date formats (including a custom format with live preview, 24 h or
12 h clock), remembering sort and filters, the last-reply line and the details pane.

Resumed sessions are named after the session's title, so terminals that show the window title
show the session name.

### Configs & skills (agent-config, optional)

agent-config keeps your agents' configs and skills the same on every device, through Atuin's
encrypted key-value store (`atuin kv`): the same server, key and account as your sessions. Setup
asks whether to turn it on; then it syncs every 15 minutes (launchd on macOS, a systemd timer on
Linux), and Home gets a **Configs & skills** section that browses it as a tree.

| What | How it's shared |
|---|---|
| Claude Code: `CLAUDE.md`, `agents`, `skills`, `commands`, `output-styles`, `rules` | Same everywhere |
| Pi: `APPEND_SYSTEM.md`, `AGENTS.md`, `mcp.json`, `extensions`, `skills`, `prompts`, `agents`, `themes` | Same everywhere |
| Codex: `AGENTS.md`, `prompts`, `skills` (not its built-in `.system` skills); `~/.agents/skills` | Same everywhere |
| `ar`'s device names | Same everywhere |
| Claude Code `settings.json` | Shared, except `hooks` and `statusLine` |
| Pi `settings.json` | Shared, except the provider and models, `deviceId` and changelog bookkeeping |
| Codex `config.toml`, `hooks.json` and `rules`, Claude Code `hooks`, Atuin's config, `ar`'s options, fish config | Per device: backed up, never sent to another device |

Anything added later to these places (a new skill, command, prompt or extension) is picked up on
the next sync. Logins, sessions, caches, `.app` bundles and files over 2 MB are never synced,
and a file that looks like it holds a key or password isn't sent. To keep a file inside a shared
folder per device (an extension written for one machine, say), list its name in
`~/.config/agent-config/own-files`, one per line.

Each sync compares this device, the store, and the version both last agreed on. A change on one
side flows to the other; a change on both sides to the same file is a conflict: the file is left
alone, a notification appears, and `agent-config resolve <file> mine|theirs` settles it. On a
device's first sync, what's already in the store wins; this device's files are backed up first,
in `~/.local/state/agent-config/`, with `prev/` holding each file as it was before sync last
changed it.

```sh
agent-config                # browse what's synced (also ar > Configs & skills)
agent-config status         # what the next sync would do
agent-config sync           # sync now
agent-config resolve claude/CLAUDE.md mine|theirs
./test-agent-config.sh      # two fake devices, touches nothing real
```

## Uninstall

**Options › Uninstall ar…** (always the last row), or `atuin-ar --uninstall`. It removes what the
installer set up for this copy of `ar`: the commands in `~/.local/bin`, the `ar` alias or function
in your shells (each edited shell file is backed up as `*.before-ar-uninstall`), agent-config's
15-minute sync timer, and the program files in `~/.local/share/atuin-ar`. A git checkout is left
for you to delete.

Then you choose what happens to your settings and data:

| Choice | Removes |
|---|---|
| Remove ar, keep my settings and data (recommended) | Nothing else: reinstalling picks up where you left off |
| Remove ar and its settings on this device | Also `ar`'s options and device names, and agent-config's settings, sync log and backups |
| Choose what to remove… | Each item, switched between keep and remove |

Synced data, meaning hidden-session marks and the configs and skills agent-config stores, can only
be removed through **Choose what to remove…**, after a second confirmation, because it's deleted for
every device. Before anything is removed you see the full list of what goes and what stays, and
can still cancel. Atuin and your sessions, your agents' own configs and skills, and fzf are never
touched.

## How it stays fast

While open, `ar` keeps one process holding the session list in memory and answers each
keystroke over a private Unix socket, in under 10 ms. Its sockets live in a per-run temporary
folder only you can open, and fzf's control socket also requires a random key.

It reads Atuin's search index (`~/.atuin/data/threads.db`) read-only. If a future Atuin
changes that layout, it falls back to `atuin threads search`.

## License

Apache License 2.0: see [LICENSE](LICENSE) and [NOTICE](NOTICE). Releases up to v0.1.1 were
published under the MIT License.

## Releases

Every change to the program on `main` publishes a new release automatically
(`.github/workflows/release.yml`): it runs the checks, builds the release with `release.sh`
(`ar.tar.gz`, its checksum, and the installer, made from `get.sh`), checks that the installer
unpacks the build, and publishes it as the latest release. It can also be run by hand from the
Actions tab.
