# How the Fish Works & Learns (Complete Developer Guide)

To tweak, debug, or extend this fish yourself, it helps to understand the **four layers** working together inside the 60 FPS loop.

```mermaid
flowchart TD
    A[Environment & Player Input<br>Food, Kelp, Cave, Cursor Speed] --> B[1. Perception Layer<br>Fish#observe discretizes world into State String]
    C[2. Biological Drives<br>Hunger, Energy, Bond, Temperament] --> B
    B --> D[3. Habit & Q-Learning Brain<br>HabitLearner chooses Action & updates Q-Table]
    D --> E[4. Steering & Physics<br>Target coordinates, drag, eating, resting]
    E --> C
    E --> A
```

---

## 1. The Perception Layer: How Continuous Pixels Become Discrete States

A 1000×700 pixel window has **700,000 possible $(x, y)$ positions**. If you fed raw pixel coordinates into a learning algorithm, the fish would take hours of real-time play just to visit the same pixel twice.

Instead, `Fish#observe` (in `lib/fish.rb`) compresses the entire world into **5 human-readable buckets** joined by `"|"`:

$$\text{State} = \text{Hunger} \mid \text{Energy} \mid \text{Food Proximity} \mid \text{Hand Tempo} \mid \text{Bond}$$

| Dimension | Possible Buckets | Count | What It Means |
| :--- | :--- | :---: | :--- |
| **Hunger** | `full`, `peckish`, `starving` | 3 | How urgently the fish needs calories |
| **Energy** | `exhausted`, `moderate`, `energetic` | 3 | Whether the fish can sprint or needs shelter |
| **Food** | `food_visible`, `no_food` | 2 | Is there uneaten food within `220px`? |
| **Hand / Cursor** | `calm_hand`, `fast_hand`, `no_hand` | 3 | Is your cursor within `150px`, and is speed `< 135 px/s`? |
| **Bond** | `wary`, `warming`, `bonded` | 3 | Current trust level with you |

Because $3 \times 3 \times 2 \times 3 \times 3 = 162$ total possible states, the state space is tiny! The fish encounters the same states (`"peckish|energetic|no_food|calm_hand|warming"`) every few seconds, allowing it to learn noticeably within **2 to 5 minutes** of real-time interaction.

> **How to tweak this:** If you add a new world feature (for example, a tank light that can be `day` or `night`), just append one more bucket (`"day"` or `"night"`) to the array at the end of `Fish#observe`. You don't have to change a single line in `HabitLearner`—the hash-based Q-table automatically adapts to new state strings!

---

## 2. The Learning Brain: Tabular Q-Learning + Spatial Habit Memory

Your fish uses two complementary learning systems inside `lib/habit_learner.rb`:

### A. Tabular Q-Learning (What Action Should I Take?)
Every `0.40` seconds (`Settings::DECISION_INTERVAL`), the fish evaluates its current state $s$, checks the reward $r$ it earned from its previous action $a$, observes the new state $s'$, and updates its Q-table using the **Bellman update rule**:

$$Q(s, a) \leftarrow Q(s, a) + \alpha \left[ r + \gamma \max_{a'} Q(s', a') - Q(s, a) \right]$$

Here is what the three constants in `config/settings.rb` actually control:

1. **`LEARNING_ALPHA = 0.22` ($\alpha$, Learning Rate)**:
   - Controls how fast new experiences overwrite old habits (`0.0` = never learns, `1.0` = only cares about the most recent experience).
   - *Tweak tip*: Raise to `0.35` if you want the fish to adapt almost immediately during quick testing; lower to `0.10` if you want slow, gradual personality development over days.
2. **`DISCOUNT_GAMMA = 0.86` ($\gamma$, Discount Factor)**:
   - Controls how much the fish cares about **future rewards** vs. **immediate rewards**. Because $\gamma = 0.86$, swimming toward food (which leads to eating a second later) propagates value back to the earlier state where it started swimming.
3. **`EXPLORE_EPSILON = 0.10` ($\epsilon$, Exploration Rate)**:
   - 90% of the time, the fish picks the highest-scoring action in `Q[state]`.
   - 10% of the time (`rand < @epsilon`), it tries a random action from `ACTIONS`. This prevents the fish from getting stuck in a rut and lets it discover that approaching your cursor is now rewarding once its bond increases.

### B. Spatial Habit Memory (Where Do You Usually Drop Food?)
Q-learning decides *what behavior mode* to enter (e.g. `:forage`), but how does the fish know *where* to wait when it is hungry and no food is in the water yet?

Every time you drop food at $(x_{\text{drop}}, y_{\text{drop}})$, `HabitLearner#record_food_drop` updates an **Exponential Moving Average (EMA)**:

$$x_{\text{pref}} \leftarrow (1 - w) \cdot x_{\text{pref}} + w \cdot x_{\text{drop}}$$

$$y_{\text{pref}} \leftarrow (1 - w) \cdot y_{\text{pref}} + w \cdot y_{\text{drop}}$$

where $w = 0.20$ (`FOOD_HABIT_WEIGHT`).
- Drop food 5–6 times in the top-left corner, and the `[F]` marker smoothly migrates there.
- Next time the fish enters `"peckish|..."` or `"starving|..."` with `"no_food"`, choosing `:forage` directs it straight to $(x_{\text{pref}}, y_{\text{pref}})$ to beg at your usual feeding spot!

---

## 3. Coupled Biology: Hunger, Energy, and Bond

Instead of flat timers, the fish's three internal drives in `lib/fish.rb` push and pull on each other like a real organism:

```mermaid
flowchart LR
    Swim[Fast Swimming<br>Effort] -->|Increases| Hunger
    Swim -->|Drains| Energy
    Hunger -->|When > 0.75<br>Slows Recovery| Energy
    Hunger -->|When > 0.88<br>Neglect Decay| Bond
    Eat[Eating Food] -->|Drops -0.34| Hunger
    Eat -->|Boosts +0.16| Energy
    Eat -->|Appetite Bonus| Bond
    Calm[Calm Cursor<br>< 110 px/s] -->|Builds Trust| Bond
    Fast[Fast Cursor<br>> 270 px/s] -->|Sharp Drop &<br>Cave Reflex| Bond
```

### 1. Hunger (`0.0` Full $\rightarrow$ `1.0` Starving)
- **Passive + Active Burn**: Every frame, hunger rises by `BASE_METABOLISM + effort * ACTIVE_METABOLISM`. A fish that sprints around constantly gets hungry nearly twice as fast as a fish resting in the cave.
- **Leaf Grazing**: When hovering in the sea leaves (`:seek_leaf`), if hunger is above `0.50`, nibbling on the leaves gently trims hunger (`-0.005/s`) down to `0.25`—it can't get "full" on leaves alone, so it still wants your pellets, but leaves keep it from starving.

### 2. Energy (`0.0` Exhausted $\rightarrow$ `1.0` Rested)
- **Nonlinear Fatigue**: Swimming drains energy proportional to $\text{effort}^{1.3}$. Slow cruising barely costs energy; darting across the tank drains it noticeably.
- **Speed Scaling**: In `target_for_action`, maximum swim speed is multiplied by `0.55 + (@energy * 0.45)`. An exhausted fish physically swims slower and squints its eye (`-` instead of `o`).
- **Two Recovery Zones**:
  - **Stone Cave (`CAVE_REST_RATE = 0.110/s`)**: Fast deep rest + velocity damping so the fish settles still inside the dark arch.
  - **Sea Leaves (`LEAF_REST_RATE = 0.045/s`)**: Moderate rest in the open water.
  - **Starvation Penalty**: If `@hunger > 0.75`, energy recovery in both zones is cut to `55%`—a starving fish cannot rest well until fed.

### 3. Bond / Trust (`0.0` Wary $\rightarrow$ `1.0` Attached)
- **Asymmetric Trust Curve (`HabitLearner#adjust_bond`)**:
  - Positive bond gains are multiplied by `1.0 - (@friendship * 0.55)`, meaning early trust is easier to earn, while reaching `0.90–1.00` requires consistent care.
  - Feeding a hungry fish gives a larger bond boost (`0.03 + @hunger * 0.06`) than stuffing a fish that is already full.
  - Holding your mouse calmly (`cursor_speed < 110`) within `125px` of the fish steadily builds bond (`+0.018/s`).
  - Jerking the mouse (`cursor_speed > 270`) within `105px` triggers a **startle reflex** (forces `:seek_cave`) and applies a steep `-0.18/s` penalty scaled by the fish's temperament (`:timid` fish lose trust `1.35x` faster when startled).

---

## 4. How to Customize & Extend the Fish Yourself

Here are three common recipes for modifying the game on your own:

### Recipe 1: Change How Fast the Fish Gets Hungry or Tired
Open `config/settings.rb` and adjust:
```ruby
BASE_METABOLISM   = 0.004  # Cut in half if you want a low-maintenance desktop pet
ACTIVE_METABOLISM = 0.006
SWIM_FATIGUE_RATE = 0.012  # Fish can swim twice as long before needing the cave
```

### Recipe 2: Teach the Fish a Brand-New Action (e.g., `:surface_beg`)
Suppose you want the fish to swim to the top water surface and blow bubbles when hungry:
1. **Register the action** in `lib/habit_learner.rb`:
   ```ruby
   ACTIONS = %i[forage seek_leaf seek_cave approach_cursor patrol surface_beg].freeze
   ```
2. **Give it a target coordinate** in `Fish#target_for_action` (`lib/fish.rb`):
   ```ruby
   when :surface_beg
     [@learner.preferred_food_x, world.bounds[:top] + 15.0, 90.0 * energy_scale]
   ```
3. **Reward it** in `Fish#compute_reward` (`lib/fish.rb`) when it begs at the surface while hungry and you drop food shortly after:
   ```ruby
   if @last_action == :surface_beg && @hunger > 0.60 && world.foods.any?
     reward += 0.75
   end
   ```

### Recipe 3: Add a New Temperament Archetype
Open `lib/habit_learner.rb` and add a new entry to `TEMPERAMENTS`:
```ruby
TEMPERAMENTS = {
  # ... existing temperaments ...
  daredevil: {
    bond_Range:      0.30..0.45,
    hunger_range:    0.40..0.60,
    energy_range:    0.85..1.00,
    trust_gain:      1.35,
    startle_penalty: 0.40 # Barely cares when you move the cursor fast!
  }
}.freeze
```

### Recipe 4: Inspect or Edit Your Fish's Brain Manually
Because `fish_memory.json` is saved as human-readable pretty JSON, you can open it in any text editor while the game is closed to see what your fish has learned:
```json
{
  "temperament": "curious",
  "friendship": 0.6842,
  "last_hunger": 0.312,
  "last_energy": 0.841,
  "preferred_food_x": 312.4,
  "preferred_food_y": 148.9,
  "q": {
    "starving|energetic|food_visible|calm_hand|bonded": {
      "forage": 2.84,
      "approach_cursor": 0.91,
      "seek_cave": -0.12
    }
  }
}
```
Delete `fish_memory.json` at any time if you want to hatch a brand-new fish with a fresh temperament!