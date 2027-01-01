# claude-account-menu

clm is a terminal menu for people who use several Claude Code accounts on one computer. Each account has its own config folder (`.claude`, `.claude-compte2` and so on). clm starts Claude Code on the one you pick and shows the 5 hour and 7 day quota of every account next to its name. Accounts are added, renamed, removed, saved and restored from its web page. It also keeps Claude Code up to date, and can sync your settings between PCs through your own Google Drive. It runs on Windows, macOS and Linux and is released under the MIT licence.

## Install

Clone the repository and run the installer for your system. [INSTALL.md](INSTALL.md) has the requirements, the update and uninstall steps and troubleshooting.

```powershell
git clone https://github.com/LetermeFlorent/claude-account-menu.git
cd claude-account-menu
powershell -ExecutionPolicy Bypass -File .\install.ps1
```

On Linux and macOS, install PowerShell 7 first and run `sh install.sh` instead. Then open a new terminal and type `clm`. What clm sends over the network and what it keeps on disk is described in [PRIVACY.md](PRIVACY.md).

## The menu

The menu opens full screen with one block per account: its number, name and plan, its e-mail address, and a 5 hour bar and a 7 day bar with the percentage, the time before the reset and a word for the pace. The plan is read again from Claude at every quota read, and an Ultra account has no 5 hour bar. Each bar is a thin line of 16 cells (`━` filled, `╌` empty) with the percentage right-aligned after it and the time before the reset in grey when the width allows. The percentage shows a decimal only when the usage API sends one (`25%`, `25.3%`, with a comma in French), never a fake `.0`. The bar turns to a stronger colour at 30 % and again at 70 %, judged on the value shown. An account at 100 % gets a badge such as "quota 5h atteint". Quotas are read in the background, one account after the other, and again every 30 seconds by default while the menu is open (see Usage poll delay). A counter next to each name shows the wait ("2m05s"), in a warning colour when the usage API has refused the call, in which case the last known values stay on screen, except a window whose reset time has passed, which shows 0 % at once. Quotas come only from the usage API. Several clm windows share what they read: the shared usage cache is checked about every 2 seconds, so a value another clm just read shows at once, and every window rereads at the same moment. A small arrow points at the number of the selected account. The header shows the clm version on the right, and the footer shows "Claude" and the Claude Code version, in the Claude orange, on the right of its last line.

The pace word comes from projecting the current percentage to the end of the window: `début` (under 10 % of the window elapsed), `faible` (projected under 70 %), `normal` (70 to 100 %), `fort` (100 to 130 %), `excessif` (over 130 %) and `épuisé` (quota used up).

The menu, the command line messages and the web page speak English or French (see Language). In a terminal that cannot draw it (input or output redirected, or no VT support) clm prints the account list with the quotas and asks for a number instead. Under 41 columns, or in a very short terminal, the menu shows one line per account. While the startup updates of clm, Claude Code and Drive run, only their bars show and only `w` and `m` work. The accounts appear when all three are done, when one fails, or after 60 seconds at most, and from then on Enter or a number starts the account at once.

### Keys

Settings, accounts (add, rename, move, remove), backups, the Google Drive connection and the sync choices are changed from the web page (key `w` or `clm --web`), not from the terminal.

Letters work in upper case too. Esc and Ctrl+C quit as well, and the footer of the menu lists the main keys.

| Key | Action |
|---|---|
| Up, Down | Move the cursor, wrapping around |
| Enter | Launch the selected account |
| `1` to `9` | Launch the account with that number |
| `m` | Read the quotas of the selected account again now |
| `u` | Install the clm update announced by "[update available]" (`[màj dispo]` in French) and restart; with none waiting it only says so |
| `y` | Run a Drive sync, when Drive is connected and this PC holds the sync phrase |
| `w` | Open the web page, where everything else is configured |
| `q` | Quit |

### Launching an account

Claude Code starts in the same terminal with `CLAUDE_CONFIG_DIR` set to the account's folder (the variable is removed for `.claude`). Just before, clm writes the account's quotas to the status line state file. The program is `~/.local/bin/claude` (`claude.exe` on Windows) if it exists, otherwise the first `claude` on the PATH. Arguments clm does not recognise go to Claude Code, and its exit code becomes clm's.

### Accounts

The web page asks for a name for a new account (it defaults to `compteN`) and creates the folder `.claude-compteN`, with N the first free number from the account count plus one. The new folder gets links to the shared items of `.claude` (the folders `agents`, `commands`, `hooks`, `plugins`, `rules`, `skills` and the files `ANTI-EMPREINTE.md`, `CLAUDE.md`, `settings.local.json`, `statusline.json`), a copy of its `settings.json`, and a `.claude.json` that skips Claude Code's welcome. Then `claude auth login` opens your browser. If claude.ai is already signed in there under another account, use a private window. An abandoned login leaves the account in the menu as "créé, mais non connecté": launch it and type `/login`.

Two accounts never share one email. A new account that signs in to an email another account already uses is removed again. An account that signs in to such an email from inside a session loses that sign-in when the session ends. `/login` is never hidden. An account whose token is expired or refused by the usage API is shown as expired, not as connected.

Removing an account takes it out of the menu and keeps its folder, or also erases the folder after clm puts a safety archive in Downloads. Only folders named `.claude-<name>` can be erased, never `.claude`, and the last account cannot be removed. A renamed account cannot have an empty name, hold a comma or match another account. Names are cut at 40 characters. The order of the menu is the order of `accounts.json`, and the web page changes it.

### Updates

At startup clm checks for a newer release of itself first. Claude Code's update and the Drive sync then run side by side, each shown as a progress bar above the accounts. The menu stays usable if a step fails and the reason shows at the bottom. When a clm update installs, the menu restarts onto it; INSTALL.md has the details.

### Several clm at once

Every terminal tab can run its own clm, and they share the work. One usage call per account is made for all of them, and the others reuse its result. One clm updates Claude Code at a time: the others wait up to 5 minutes, or skip a check another clm made in the last 2 minutes. The check for a new clm release works the same way. A Drive sync another clm has started is left to it, and one it just finished is not repeated. Once a clm has installed a new version, every other running clm restarts onto it as soon as its menu is idle, never in the middle of a Claude Code session.

## Command line

The options below work without the menu, and `clm --help` prints them all with the keys, the variables and the files. Options exit with 0, or 1 and a reason on the last line. Settings, accounts (add, rename, move, remove), backups, the Google Drive connection and the sync choices are changed from the web page (key `w` or `--web`).

| Option | What it does |
|---|---|
| `clm -N` | Launch account N (1 to 9) without the menu; other arguments go to Claude Code |
| `clm --reopen <folder> <id>` | Reopen a conversation on its account, in its folder; the menu opens if it is already open elsewhere |
| `--list` | One line per account: number, name, folder, e-mail |
| `--usage` | Print the quotas and the pace words, then exit |
| `--backups` | List the archives clm made on this PC |
| `--prefs` | Print the skills and MCP servers synced to this PC, read only |
| `--version` | Print clm and Claude Code versions |
| `--update` | Check for a newer clm, then run the Claude Code update for every account |
| `--no-update` | Skip both updates for this run |
| `--web` | Open the menu with the web page; needs an interactive terminal |
| `--help`, `-h` | Print the full help |

Drive options: `--drive-status`, `--sync [--force]`, `--sync-key`, `--sync-key-reset` and `--sync-key-forget`.

## Backup and restore

The web page writes `claude-comptes-<date>.zip` to your Downloads folder (`.tar.gz` on Linux without `bsdtar`). It holds the chosen account folders, `.claude.json` and `.mcp.json` when `.claude` is chosen, the account list, and the clm scripts from `~/.local/bin`. Conversations, caches and hidden folders in `skills` are left out, and so are the shared items of accounts other than `.claude`. The archive is not encrypted and, on Windows and Linux, contains the login tokens: keep it private.

The web page lists up to nine of the most recent archives that clm itself made on this PC, which it recognises by name and size against its own record, then lets you pick accounts. The archive's signature is checked at restore time. Before overwriting, clm saves the accounts already present, and it refuses an archive made by a newer clm. Restoring unpacks only account items, so files missing from the archive stay as they are. A restore that changes hooks, MCP servers, environment variables or permissions fails with a message asking to confirm it in the web page. A token that was renewed since the backup may need a fresh `/login`.

## Syncing between PCs

The web page connects Google Drive. A browser window opens for Google sign-in, then clm asks for a sync phrase of at least 12 characters (twice on a new Drive, once if the Drive already has one). Every PC needs the same phrase. It is asked by the web page (`clm`, key `w`), never by background jobs. Key `y` runs a sync once Drive is connected and this PC holds the phrase; otherwise it points to the web page. What gets synced, how it is encrypted and what stays readable is in PRIVACY.md.

Automatic sync is on by default. It runs in the background when the menu opens, when you launch an account, and while Claude Code runs through a small hidden watcher that starts with the account, uses low priority and stops itself. Files over 5 MB go up in resumable 8 MB chunks, encrypted as they are read. A sync takes a Drive lock, so only one clm syncs at a time. When both sides changed a file, the one modified later wins and the other is saved as `<file>.conflit-<PC name>` (characters other than letters, digits, `_` and `-` become `_`). On the first sync of a PC, a file changed on both sides takes the Drive copy and the local one is kept the same way. A sync that would delete more than 20 files and more than a tenth of the known files is blocked until you run `clm --sync --force`. Files inside a `.git` folder are left out of that count, since Git removes many of them on its own when it packs objects.

The watcher checks local changes after 2 seconds of quiet (at most 30 seconds after the first one, and never more than every 30 seconds), looks at Drive every 30 seconds, and ends after a last pass when no Claude Code session of this PC is left.

Login tokens are exchanged too, and the one that expires later wins, so an account stays signed in on every PC. They are matched by e-mail address, so the same account may sit in a different folder on each PC. Only use one account in one place at a time: two Claude Code sessions renewing the same token can sign each other out.

The Drive section of the web page lists synced skills and MCP servers with check boxes for this PC and for the other PCs. Unchecking asks for confirmation, and erasing everywhere works only on this PC's own list. Skills go to the Drive trash, so they can be recovered there. `clm --prefs` prints the same list, read only.

## Web page

Key `w` or `clm --web` opens a page at `http://127.0.0.1:<port>/` in your browser, served by clm while the menu is open and closed with it; outside an interactive terminal `--web` exits with 1. The page has four sections: Accounts (quotas, add, rename, move, remove), Drive (connect, automatic sync, sync now, synced skills and MCP servers), Backups (save, list, restore) and Settings (page language and theme, terminal colours and animations, the usage poll delay, shared conversations). A header holds the clm version and an update button.

The first address carries a code that works once and expires after 60 seconds. The page then keeps a session cookie (`HttpOnly`, `SameSite=Strict`, gone when the browser closes), and only requests addressed to `127.0.0.1:<port>` are answered. The Content-Security-Policy is strict (`default-src 'none'`, with scripts, styles and requests allowed from the page's own origin only, and images from it or inline), so nothing is loaded from outside. Actions run inside clm: while the menu is busy in the terminal, the page greys its controls and says so. Adding an account, connecting Drive and installing a clm update finish in the terminal.

## Language

The terminal menu, the command line messages and the web page come in English and French. The language is, in order: the choice made in the page's language selector (saved as `lang` in `display.json`: `auto`, `en` or `fr`), the `CLM_LANG` variable, the system language (Windows UI culture, macOS `AppleLanguages`), then `LC_ALL`, `LC_MESSAGES` and `LANG`. A value starting with `fr` gives French, any other gives English, and English is the default.

## Colours and animation

The console palette is chosen in this order: the `STATUSLINE_BG` variable (`dark` or `light`), then the palette chosen in the web page, then what the terminal reports for its own background (`COLORFGBG`, the Windows Terminal profile in use, an OSC 11 query where the terminal can answer), then the system theme (Windows registry, macOS appearance, GNOME, GTK or KDE), then dark. `NO_COLOR` switches colours off, and terminals without true colour get 256 or 16 colour palettes. The animations follow `CLM_ANIM` (`0` or `1`), the web page and the system setting for reduced motion.

The web page follows the system theme live and is light by default. Its theme selector offers system, light and dark, and the choice is saved as `webTheme` in `display.json`.

## Usage poll delay

The quotas are read again every 30 seconds by default. The usage field in the Settings section of the web page changes it from 15 to 600 and saves it as `usagePoll` in `display.json`. The console has no screen for it.

## Shared conversations

Off by default. The Conversations switch in the Settings section of the web page makes every launch copy the `projects` folder of each account (session files and Claude memory) into the other accounts, so `/resume` lists the same conversations in all of them. The copy only adds: a file missing in an account is copied, a copy that is the start of a longer one is extended, and a file that differs in any other way is left as it is. Nothing is deleted or overwritten. The choice is saved in `sessions-sync.json`.

## Files

The state folder is `%LOCALAPPDATA%\clm` on Windows, `~/Library/Application Support/clm` on macOS and `$XDG_STATE_HOME/clm` (default `~/.local/state/clm`) on Linux.

| File | Content |
|---|---|
| `accounts.json` | The account list, `[{Label, Dir}]` in menu order |
| `display.json` | Palette, animation, language, web theme and usage poll delay |
| `sessions-sync.json` | Whether conversations are shared between the accounts |
| `drive.json` | Google tokens and the PC name; secret |
| `env` | Yours, optional: one `NAME=value` per line, set for Claude Code at each launch. clm never writes it, so updates keep it |
| `sync-key` | The sync key; absent on macOS, which uses the Keychain |
| `sync-choice.json`, `sync-catalog.json` | Per-PC sync choices |
| `backup-key`, `backup-marks.txt` | Recognition of the archives clm made |

Smaller files here are locks, stamps and sync bookkeeping. Elsewhere, the quota cache, shared by every clm, is `usage.json` in `%LOCALAPPDATA%\claude-menu`, `~/Library/Caches/claude-menu` or `$XDG_CACHE_HOME/claude-menu` (default `~/.cache/claude-menu`), the status line state is in a `claude-statusline` folder next to the state folder, and the program files, with the `lang` and `clm-web` folders, are in `~/.local/bin`. A damaged `accounts.json` is copied aside as `accounts.json.bad-<date>` and defaults are used.

## Tests

`tests/run.ps1` runs every `*.checks.ps1` file under `tests` in a temporary sandbox, with no network and no real account, and exits with a non-zero code on any failure. Run it with `powershell -File tests\run.ps1` or `pwsh -File tests/run.ps1`. CI runs it on Linux, macOS and Windows for every push and pull request, with PowerShell 7 everywhere and Windows PowerShell 5.1 as well on Windows, plus a lint and an install smoke test.

## Limits

The number keys cover the first nine accounts. Quotas come from an undocumented Anthropic API and token renewal from an undocumented OAuth endpoint, so either may change or refuse calls. The same account open on two PCs at once can end up signed out on one of them, and the menu then warns with "ouvert sur <PC>".
