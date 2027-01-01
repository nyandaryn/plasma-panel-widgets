# Instructions for AI agents

Part 1 is for installing and configuring the widgets on a user's computer. Part 2 is for changing the code.

| Folder | Widget id |
|---|---|
| `sysbar/` | `io.github.nyandaryn.sysbar` |
| `ailimits/` | `io.github.nyandaryn.ailimits` |

# Part 1: install and configure

## Rules

- Run everything as the desktop user, never with `sudo`. If a system package is missing, tell the user its name and let
  them decide.
- Never print, copy or edit `~/.claude/.credentials.json` or the Codex sign-in files. You do not need their contents.
- Change only these two widgets. Leave other widgets and panels as they are.
- Restarting Plasma's shell makes the panel disappear for a few seconds. Tell the user before you do it.
- AI Limits uses the user's Claude Code token with an undocumented Anthropic API. Unless the user has already agreed, show
  them "Before you use it" in `README.md` and ask before you add the widget with Claude turned on.

## 1. Check the computer

```sh
plasmashell --version                       # must be 6.x
command -v kpackagetool6 busctl lsblk kstart python3
busctl --user list | grep org.kde.plasmashell   # no output: Plasma is not running in this session
lsblk -dno NAME,TYPE,SIZE,MODEL             # disks
command -v claude codex                     # services AI Limits can show
```

Over SSH or in a container, `busctl --user` may fail. Then do step 2 and ask the user to add the widgets by hand.

List the GPU sensors and check that the ones Sysbar needs exist:

```sh
busctl --user --json=short call org.kde.ksystemstats1 /org/kde/ksystemstats1 org.kde.ksystemstats1 allSensors |
python3 -c '
import json, sys
names = json.load(sys.stdin)["data"][0]
print("missing:", [s for s in ("cpu/all/usage", "memory/physical/usedPercent", "network/all/download") if s not in names])
print("GPUs:", sorted({n.split("/")[1] for n in names if n.startswith("gpu/")} - {"all"}))
print("disks:", sorted({n.split("/")[1] for n in names if n.startswith("disk/")} - {"all"}))'
```

## 2. Install

From the root of this repository:

```sh
scripts/install.sh                # both; or name one: scripts/install.sh sysbar
```

The script installs a new widget and upgrades an installed one. After an upgrade, a widget that is already on the panel
keeps running its old code until `systemctl --user restart plasma-plasmashell`.

## 3. Add to the panel

This adds each widget to the first horizontal panel, unless some panel already has it. Remove an id from the list if the
user does not want that widget.

```sh
busctl --user call org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell evaluateScript s '
const ids = ["io.github.nyandaryn.ailimits", "io.github.nyandaryn.sysbar"];
const all = panels();
const panel = all.find(p => p.formFactor === "horizontal");
for (const id of ids) {
    if (all.some(p => p.widgets(id).length)) print(id + ": already there\n");
    else if (!panel) print(id + ": no horizontal panel\n");
    else print(id + ": added, widget " + panel.addWidget(id).id + "\n");
}'
```

New widgets go to the end of the panel, after the clock. The user can move them: right-click the panel, choose
**Show Panel Configuration**, and drag. Tell the user this instead of editing Plasma's configuration files.

## 4. Configure

Set only what the user needs; the defaults suit most computers. Ask only what you cannot find out yourself.

**Sysbar**

| Key | Default | Meaning |
|---|---|---|
| `showCpu`, `showGpu`, `showRam`, `showSwap`, `showNetwork`, `showDisk` | `true` | Show this part |
| `showTemperature` | `true` | Show the CPU and GPU temperature next to the percentage |
| `colorUnits` | `true` | Color the unit prefix: Ki gray, Mi green, Gi red |
| `disks` | empty | Disks to add together, such as `nvme0n1,sda`. Empty: all physical disks |
| `gpu` | empty | GPU sensor, such as `gpu1`. Empty: all GPUs, with the temperature of `gpu0` |

- No GPU in step 1: `showGpu` = `false`. No swap (`swapon --show` prints nothing): `showSwap` = `false`.
- Several GPUs: ask which one to show, or leave `gpu` empty.
- Use only disk names that `lsblk -d` prints. Do not use partitions, LUKS volumes or `all`: the same traffic would be
  counted twice.

**AI Limits**

| Key | Default | Meaning |
|---|---|---|
| `showClaude`, `showCodex` | `true` | Show this service |
| `refreshMinutes` | `5` | Time between requests, 1–120. Do not go below 5 without a reason |
| `codexPath` | empty | Absolute path of `codex`. Empty: search `PATH` and the usual folders |
| `showSeparator` | `false` | Thin line on the right edge. Useful when Sysbar stands to the right |

- Hide a service whose CLI is not installed.
- If `codex` is in an unusual place, such as an nvm folder, set `codexPath` to the output of `command -v codex`.

Write settings through Plasma. The change applies at once, without a restart:

```sh
busctl --user call org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell evaluateScript s '
const settings = {
    "io.github.nyandaryn.sysbar": { showSwap: false, disks: "nvme0n1" },
    "io.github.nyandaryn.ailimits": { showCodex: false, showSeparator: true }
};
for (const panel of panels())
    for (const id in settings)
        for (const widget of panel.widgets(id)) {
            widget.currentConfigGroup = ["General"];
            for (const key in settings[id]) {
                widget.writeConfig(key, settings[id][key]);
                print(id + " " + key + " = " + widget.readConfig(key) + "\n");
            }
            widget.reloadConfig();
        }'
```

The values above are only an example. Replace them with what this computer needs.

## 5. Check the result

```sh
journalctl --user -u plasma-plasmashell --since "-2 min" --no-pager | grep io.github.nyandaryn    # expect no errors
python3 -I ailimits/contents/code/fetch.py claude codex | python3 -c '
import json, sys
for name, data in json.load(sys.stdin).items(): print(name, "windows:", len(data["windows"]), "error:", data["error"])'
```

Name only the services that are turned on. Success is at least one window and `error: None`.
In the journal, ignore lines about `cfg_…Default` properties: Plasma prints them when a settings page opens.

| Problem | What to do |
|---|---|
| `not signed in to Claude Code` | The user signs in: `claude`, then `/login` |
| `token expired, start Claude Code to renew it` | The user starts Claude Code once. Never refresh the token yourself: it can sign out open sessions |
| `server answered HTTP 429` | Wait, and raise `refreshMinutes` |
| `codex not found` | Set `codexPath` |
| `Codex did not answer` | Run `codex login status`; the user signs in with `codex login` |
| Sysbar shows `–` | That sensor is missing: check that `ksystemstats` is installed, or hide that part |
| Disk speed stays at 0 | Compare `disks` with `lsblk -dno NAME`; clear it to go back to automatic |
| The widget is not in the list or shows an error | Restart Plasma's shell, then read the journal as above |

Finish by telling the user what you installed, which settings you changed, and how to undo it.

## Undo

```sh
busctl --user call org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell evaluateScript s '
for (const panel of panels())
    for (const id of ["io.github.nyandaryn.ailimits", "io.github.nyandaryn.sysbar"])
        for (const widget of panel.widgets(id)) widget.remove();'
kpackagetool6 -t Plasma/Applet --remove io.github.nyandaryn.ailimits
kpackagetool6 -t Plasma/Applet --remove io.github.nyandaryn.sysbar
rm -f ~/.cache/plasma-ailimits.json
```

# Part 2: change the code

Each widget is a plain Plasma package without a build step:

- `metadata.json`: id, name and version. Never change the id: Plasma would treat it as a different widget.
- `contents/config/main.xml`: settings and defaults. `contents/ui/ConfigGeneral.qml` is their page. When you add a setting,
  change both, and the tables in this file.
- `contents/ui/main.qml`: data, tooltip and layout. The other QML files draw one cell each.
- `ailimits/contents/code/fetch.py`: gets the limits and prints JSON. Standard library only.

Keep these decisions:

- Sysbar does not use the `disk/all` sensors: they count an encrypted partition twice.
- `fetch.py` never refreshes the Claude token and never prints or caches it.
- Cells have a fixed width, so the panel does not move when numbers change.
- Colors come from `Kirigami.Theme`, so light and dark schemes both work. The exception is the unit prefixes in
  `RateCell.qml`: they have a fixed set for each, chosen to stay distinct under a warm night light filter.
- Text the user sees goes through `i18n()`. Everything in the repository is in English.

Try a change without touching the panel: run `scripts/install.sh`, then `plasmawindowed io.github.nyandaryn.sysbar`, and
read the QML errors in the terminal. Check a light and a dark color scheme.

For a release, raise `Version` in `metadata.json` and run `scripts/package.sh`.
