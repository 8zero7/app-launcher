# app-launcher

One command to pick local apps and run them in a split terminal UI: process list on the left, that app’s logs on the right.

Language-agnostic. If a command starts in a shell, it belongs in the Procfile — Node, Go, Java, Python, whatever.

```text
./dev
  → checkbox list of Procfile apps
  → optional pre-boot script (Docker, minikube, …)
  → mprocs (apps | logs)
```

## Why this exists

A monorepo (or a folder of sibling repos) usually means one terminal per service. This replaces that with:

1. A picker so you start only what you need
2. An optional **pre-boot** hook for infra
3. A fixed process table so boot logs do not turn into a smoothie

It does **not** replace Docker Compose, Doppler, or your language toolchain. Those stay in the Procfile and `boot.sh`.

## Requirements

| Tool                                                    | Required | Why                                                                  |
| ------------------------------------------------------- | -------- | -------------------------------------------------------------------- |
| [mprocs](https://github.com/pvolok/mprocs)              | Yes      | Split UI after you pick apps                                         |
| bash 3.2+                                               | Yes      | `./dev` itself (macOS stock bash is fine)                            |
| [gum](https://github.com/charmbracelet/gum)             | Optional | Nicer checkbox / confirm prompts. Without it, a built-in TUI is used |
| [Overmind](https://github.com/DarthSim/overmind) + tmux | Optional | `--stream` only (classic interleaved logs)                           |

```bash
brew install mprocs
brew install gum        # optional
brew install overmind tmux   # optional, --stream only
```

`./dev` must run in a real TTY. For scripts / CI use `--all` or `-l`.

## Quick start

Copy the examples, then point the Procfile at your apps.

```bash
git clone git@github.com:8zero7/app-launcher.git
cd app-launcher

cp config.example.yml config.yml
cp Procfile.example Procfile
cp boot.example.sh boot.sh   # skip if you have no infra to start

chmod +x dev boot.sh
./dev
```

`config.yml`, `Procfile`, and `boot.sh` are gitignored. The repo ships examples only so each machine / project can keep its own list of apps.

### Drop it next to your apps

`./dev` treats its own directory as the working root. Procfile commands typically `cd` into sibling folders:

```text
~/Projects/my-platform/
  app-launcher/          ← this repo (or a copy of `dev` + config)
  web/
  api/
  worker/
  docker/docker-compose.yml
```

```procfile
web:    cd ../web && pnpm start:dev
api:    cd ../api && go run ./cmd/api
worker: cd ../worker && ./mvnw spring-boot:run
```

Or put `dev`, `config.yml`, and `Procfile` at the platform root and drop the `../`.

## Layout

```text
dev                   # launcher (the only script you run)
config.example.yml    # copy → config.yml
Procfile.example      # copy → Procfile
boot.example.sh       # copy → boot.sh (optional)
```

After copy:

| File         | Tracked?        | Role                                |
| ------------ | --------------- | ----------------------------------- |
| `dev`        | yes             | Picker + mprocs                     |
| `config.yml` | no (gitignored) | Title, Procfile path, pre-boot path |
| `Procfile`   | no              | Apps to offer                       |
| `boot.sh`    | no              | Optional infra / setup              |

## `config.yml`

Flat YAML only — `key: value`. No nesting. Missing file → built-in defaults.

```yaml
title: My Apps
procfile: Procfile
preboot: boot.sh
```

| Key        | Default    | Meaning                                                  |
| ---------- | ---------- | -------------------------------------------------------- |
| `title`    | `My Apps`  | Label on the picker and the mprocs pane                  |
| `procfile` | `Procfile` | Process list. Relative to `dev`’s directory, or absolute |
| `preboot`  | `boot.sh`  | Pre-boot script. Same path rules                         |

Quotes around values are optional.

If `preboot` does not exist on disk, **the pre-boot question is not shown**. No file, no prompt.

## Procfile

Standard Foreman shape: `name: command`. Blank lines and `#` comments are ignored.

```procfile
web:    cd ../web && pnpm start:dev
api:    cd ../api && go run ./cmd/api
worker: cd ../worker && python -m app.worker
```

Rules that matter:

- The command is a **shell string** run with cwd = the directory that contains `dev`
- First `:` splits name from command (`http://` in the command is fine)
- Do not put a Heroku `release:` line in this file — it will show up as an “app”
- Use a `Procfile.dev` (and point `config.yml` at it) if your deploy Procfile is sacred

`./dev` does not set `PORT`. Your command / env manager (Doppler, direnv, `.env`) owns ports.

## Pre-boot (`boot.sh`)

Optional script run **after** you pick apps and **before** mprocs, if you say yes.

Default prompt is **No**. Ctrl+C aborts the whole launch (apps are not started).

The example brings up Compose services:

```bash
#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$ROOT/docker"
docker compose up -d postgres rabbitmq redis
```

Replace that with whatever the machine needs: `minikube start`, `tilt up`, generating keys, `doppler setup`. If the file is executable it is run directly; otherwise `bash boot.sh`.

Skip the prompt for one run:

```bash
./dev --no-preboot
# --no-infra is an alias
```

## CLI

```text
./dev                 picker, then optional pre-boot, then mprocs
./dev --all           every Procfile process (no picker)
./dev -l web,api      named subset (no picker)
./dev --no-preboot    do not ask about boot.sh
./dev --stream        Overmind log stream instead of mprocs
./dev -h
```

| Flag                          | Effect                                               |
| ----------------------------- | ---------------------------------------------------- |
| _(none)_                      | Interactive picker (all checked). Needs a TTY        |
| `--all`                       | Start every process in the Procfile                  |
| `-l a,b`                      | Start only those names                               |
| `--no-preboot` / `--no-infra` | Never run / never ask about pre-boot                 |
| `--stream`                    | Interleaved Overmind logs (requires Overmind + tmux) |

## After launch (mprocs)

```text
┌─────────────┬─────────────────────────┐
│ web   RUN   │  web's stdout/stderr    │
│ api   RUN   │                         │
│ worker EXIT │                         │
└─────────────┴─────────────────────────┘
```

| Key               | Action                               |
| ----------------- | ------------------------------------ |
| `↑` `↓` / `j` `k` | Select an app (right pane follows)   |
| `Ctrl-a`          | Focus the log pane (again to return) |
| `r`               | Restart selected                     |
| `R`               | Hard restart                         |
| `x`               | Stop (SIGTERM)                       |
| `s`               | Start if stopped                     |
| `q`               | Quit (soft-stop all)                 |
| `Q`               | Force quit                           |

One process dying does not tear down the others.

### `--stream` (Overmind)

Same Procfile, one combined log. Overmind is told `--no-port` so it does **not** inject Foreman-style `PORT=5000`, `5100`, … (that fights Doppler / `.env`). `--any-can-die` keeps the session up if one process exits.

```bash
overmind restart api
overmind connect api    # tmux attach; detach with Ctrl-b d
overmind quit
```

## Flow

```mermaid
flowchart TD
  start["./dev"] --> cfg["Load config.yml if present"]
  cfg --> proc["Parse Procfile names"]
  proc --> mode{"TTY picker?"}
  mode -->|default| pick["gum or built-in checkboxes"]
  mode -->|--all / -l| subset["Use all or named list"]
  pick --> bootQ{"preboot file exists?"}
  subset --> bootQ
  bootQ -->|no| run
  bootQ -->|yes and not --no-preboot| ask["Run pre-boot script? default No"]
  ask -->|Yes| boot["Run boot.sh"]
  ask -->|No| run
  ask -->|Ctrl+C| abort["Exit"]
  boot --> run{"--stream?"}
  run -->|no| mprocs["mprocs: list + logs"]
  run -->|yes| overmind["overmind start"]
```

## Picker keys (no gum)

If gum is not installed:

| Key                  | Action     |
| -------------------- | ---------- |
| `↑` `↓` / `j` `k`    | Move       |
| `space`              | Toggle     |
| `a` / `n`            | All / none |
| `enter`              | Continue   |
| `q` / `Esc` / Ctrl+C | Abort      |

With gum: space toggles, enter confirms. Ctrl+C on the list or the pre-boot question exits; it does not continue.

## Notes

- **macOS bash 3.2** is supported on purpose. Do not assume `mapfile` or fractional `read -t`.
- **Line endings** must be LF. A CRLF shebang becomes `env: bash\r: No such file or directory`.
- **gum** confirm treats Ctrl+C as exit 130. The script does not swallow that as “No.”
- Copying `dev` alone is enough if you also drop a Procfile next to it. `config.yml` and `boot.sh` are optional.

## Troubleshooting

| Symptom                                     | Likely cause                                                                   |
| ------------------------------------------- | ------------------------------------------------------------------------------ |
| `mprocs not found`                          | `brew install mprocs`                                                          |
| `Supported config extensions: lua, yaml, …` | Internal: temp config must end in `.yaml` (already handled in `dev`)           |
| `not a tty`                                 | Piped / non-interactive shell — use `--all` or `-l`                            |
| Apps bind `5000` under `--stream`           | Something else set `PORT`. Overmind is launched with `-N` / `OVERMIND_NO_PORT` |
| Pre-boot question never appears             | `boot.sh` (or `preboot:` path) is missing                                      |
| `release` shows in the picker               | Deploy Procfile leaked in — use `Procfile.dev`                                 |
| Ctrl+C on pre-boot still starts apps        | Old `dev`; current script exits on non-0/1 gum status                          |

## License

Use it. Don’t file issues about the I-beam.
