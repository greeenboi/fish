# ><(((($o> ASCII Fish

[![Latest Tag](https://img.shields.io/github/v/tag/greeenboi/fish?sort=semver)](https://github.com/greeenboi/fish/tags)
[![Build Status](https://img.shields.io/github/actions/workflow/status/greeenboi/fish/<main.yml>)](https://github.com/greeenboi/fish/actions)

A pure-ASCII artificial life & reinforcement learning sandbox built in **Ruby** and **Gosu**.

Watch a single virtual fish live, swim, forage, rest in kelp or caves, and **learn your personal interaction habits** over time using tabular Q-learning, spatial exponential moving averages, and coupled biological drives (Hunger, Energy, and Bond).

---

## Features

- **100% Monospace ASCII Art UI**: Animated water waves, swaying sea leaves, stone shelter cave, floating bubbles, glass-tap ripples, directional fish sprites, and live mood indicators (`<3`, `!!`, `zZz`, `.oO`, `♪`, `~`).
- **Dual-Window Architecture**:
  - **Window 1 (Aquarium View)**: Auto-scales to ~72% width / ~82% height of your monitor for an uncluttered view of the habitat.
  - **Window 2 (Controls & Brain Telemetry)**: A companion Gosu process linked via non-blocking localhost UDP (`127.0.0.1:45678` / `45679`) displaying live vitals, active sensor keys, learned Q-values, and clickable ASCII controls.
- **Distinct Starting Personalities**: New fish roll one of four temperaments (`:timid`, `:curious`, `:glutton`, `:chill`) that shape their starting vitals, spawn zone, trust gain rate, and startle sensitivity.
- **Persistent Memory (`fish_memory.json`)**: Your fish remembers its bond with you, its Q-table, and the exact tank coordinates where you usually drop food across runs.

---

## Requirements & Installation

1. **Ruby 4.0+**
2. **Gosu Gem** (and SDL3 system dependencies if on Linux/macOS):

```bash
# macOS (Homebrew)
brew install sdl3
gem install gosu

# Ubuntu / Debian
sudo apt-get install build-essential libsdl2-dev libsdl2-ttf-dev libpango1.0-dev libgl1-mesa-dev libopenal-dev libsndfile-dev libmpg123-dev
gem install gosu

# Windows (RubyInstaller with DevKit)
gem install gosu
```

---

## Running the Sandbox

From inside the `ascii_fish_tank/` folder:

```bash
ruby main.rb
```


---

## Controls

### In Window 1 (The Fish Tank)
| Input | Action |
| :--- | :--- |
| **Left Click** or **`1`** | Drop a food pellet `(@)` at your cursor & update your `[F]` feeding habit zone |
| **Right Click** or **`G`** | Gently tap the glass `( * )` to create a ripple that calls a curious/bonded fish |
| **`H`** | Toggle the faint `[F]` spatial habit marker showing where the fish expects food |
| **Move Mouse Slowly** | Renders a calm `( o )` hand — lingering near the fish slowly builds Bond |
| **Move Mouse Fast** | Renders a red `--*--` shockwave — startles the fish into the cave and lowers Bond |
| **`ESC`** | Save memory to `fish_memory.json` and exit |

### In Window 2 (Control Deck)
- **Click any ASCII button** or press **`[1]`**, **`[2]`**, **`[G]`**, or **`[H]`** to feed, drop a 3-pellet pinch, tap the glass, or toggle the habit overlay while watching the Q-table update live.

---

## Project Layout

```text
ascii_fish_tank/
├── main.rb                  # Process launcher (starts TankWindow + ControlWindow)
├── config/
│   └── settings.rb          # Screen sizing, UDP ports, metabolism & RL constants
├── lib/
│   ├── ipc_bus.rb           # Non-blocking UDP socket bridge between the two windows
│   ├── world_items.rb       # Habitat props, sinking food, bubbles, ripples, bounds
│   ├── habit_learner.rb     # Tabular Q-Learning, spatial habit tracker, JSON I/O
│   ├── fish.rb              # Coupled metabolism (hunger/energy/bond) & steering
│   ├── ascii_renderer.rb    # Monospace ASCII sprite & habitat renderer
│   ├── tank_window.rb       # Window 1: Main simulation & habitat loop
│   └── control_window.rb    # Window 2: Telemetry dashboard & ASCII buttons
└── fish_memory.json         # Created automatically on exit
```

--

## Commands

#### Build Command

```sh
bundle install
ruby script/stage_gosu_extension.rb
mkdir -p dist

ocran --gemfile Gemfile --gem-full \
  --output dist/fish --chdir-exe-dir \
  main.rb Gemfile Gemfile.lock README.md how-it-works.md config lib
```