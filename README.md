# Plasma Panel Widgets

Two compact widgets for a horizontal KDE Plasma 6 panel.

| Widget | What it shows |
|---|---|
| **Sysbar** | CPU and GPU with temperature and a one-minute graph, RAM, swap, network and disk speed |
| **AI Limits** | How much of your Claude Code and ChatGPT (Codex) subscription limits is used, and when they reset |

**Sysbar**

![Sysbar](docs/sysbar.png)

**AI Limits**

![AI Limits](docs/ailimits.png)

## Install

You need KDE Plasma 6 on Linux.

```sh
git clone https://github.com/nyandaryn/plasma-panel-widgets.git
cd plasma-panel-widgets
scripts/install.sh            # both; or: scripts/install.sh sysbar
```

Then right-click the panel, choose **Add or Manage Widgets…**, and drag **Sysbar** or **AI Limits** onto it.

To upgrade, run `git pull` and `scripts/install.sh` again, then restart Plasma's shell with
`systemctl --user restart plasma-plasmashell`.

### Let an AI agent do it

Paste this to Claude Code, Codex or another agent that can run commands on your computer:

> Clone https://github.com/nyandaryn/plasma-panel-widgets and follow its AGENTS.md to install both widgets, add them to my panel and configure them for this computer.

## Sysbar

- CPU, GPU, RAM and swap turn orange from 75% and red from 90%. Temperatures turn orange from 80 °C and red from 90 °C.
- Unit prefixes have their own colors: Ki gray, Mi green, Gi red. They stay distinct under a warm night light filter.
- Hover for video memory and exact amounts. Click to open System Monitor.

In the widget's settings you can hide any part, turn the temperatures or the unit colors off, and choose the disks and the GPU.
By default all physical disks are added together. After plugging in a new disk, choose **Detect Disks Again** in the
right-click menu.

It uses the same sensors as Plasma's System Monitor, so `ksystemstats`, `libksysguard` and `kquickcharts` must be
installed. Most Plasma distributions include them.

## AI Limits

Each row is a service and each column is a limit window: 5 hours (clock) or a week (calendar). The 5-hour column
appears only if at least one service has such a limit. A gradient bar with ∞ means the service has no limit for that window.

- The mark on a bar shows how much of the window has passed. If the fill is past the mark, you are using the limit faster
  than time goes by.
- Hover for the plan, exact reset times and limits of separate models. Click to refresh.
- A dimmed row shows old data; the tooltip says why.

It needs Python 3 and a signed-in [Claude Code](https://claude.com/claude-code) and/or
[Codex CLI](https://github.com/openai/codex). If you use only one, hide the other in the settings.

### Before you use it

- **Your Claude sign-in.** The widget reads the access token that Claude Code keeps in `~/.claude/.credentials.json`
  and sends it only to `api.anthropic.com` to ask for your usage. It does not change, refresh or copy the token.
- **Undocumented API.** Anthropic does not document that usage endpoint, so it can stop working at any time. Check that
  Anthropic's terms allow this use of your account; if you are not sure, turn Claude off in the settings.
- **ChatGPT.** The widget asks the local `codex app-server` and does not read your OpenAI sign-in itself.
- **Cache.** The last percentages, reset times and plan names are kept in `~/.cache/plasma-ailimits.json`.

This is an unofficial project, not affiliated with or endorsed by Anthropic or OpenAI. Claude, ChatGPT, OpenAI and
their logos are trademarks of their owners.

## Remove

Remove the widgets from the panel, then:

```sh
kpackagetool6 -t Plasma/Applet --remove io.github.nyandaryn.sysbar
kpackagetool6 -t Plasma/Applet --remove io.github.nyandaryn.ailimits
rm -f ~/.cache/plasma-ailimits.json
```

## Development

[AGENTS.md](AGENTS.md) describes the code and how to test it. `scripts/package.sh` builds `.plasmoid` files in `dist/`.

The code was written with the help of AI.

## License

[MIT](LICENSE). The Claude and OpenAI icons come from [lobe-icons](https://github.com/lobehub/lobe-icons), also under
the [MIT license](ailimits/contents/icons/LICENSE.lobe-icons).
