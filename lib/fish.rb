# lib/fish.rb
require_relative "../config/settings"

class Fish
  attr_reader :x, :y, :vx, :vy, :facing, :anim_frame,
              :hunger, :energy, :last_action, :state, :learner, :status_note

  def initialize(world, learner)
    b = world.bounds
    # Randomize starting position based on temperament
    @x =
      case learner.temperament
      when :timid   then b[:right] - rand(60.0..140.0) # starts near the cave
      when :chill   then b[:left]  + rand(80.0..200.0) # starts near the kelp
      else               rand((b[:left] + 100.0)..(b[:right] - 100.0))
      end
    @y = rand((b[:top] + 80.0)..(b[:bottom] - 60.0))

    @vx             = rand(-25.0..25.0)
    @vy             = 0.0
    @facing         = @vx >= 0 ? :right : :left
    @hunger         = learner.initial_hunger
    @energy         = learner.initial_energy
    @learner        = learner
    @decision_timer = 0.0
    @anim_timer     = 0.0
    @anim_frame     = 0
    @state          = "waking_up"
    @last_action    = :patrol
    @status_note    = "Exploring the tank"
  end

  def observe(world, cursor_x, cursor_y, cursor_speed)
    nearest_food = world.foods.reject(&:eaten).min_by { |f| Math.hypot(f.x - @x, f.y - @y) }
    food_dist    = nearest_food ? Math.hypot(nearest_food.x - @x, nearest_food.y - @y) : 999.0
    cursor_dist  = Math.hypot(cursor_x - @x, cursor_y - @y)

    h_bucket =
      if @hunger > 0.70    then "starving"
      elsif @hunger > 0.38 then "peckish"
      else                      "full"
      end

    e_bucket =
      if @energy < 0.30    then "exhausted"
      elsif @energy < 0.60 then "moderate"
      else                      "energetic"
      end

    f_bucket = food_dist < 220 ? "food_visible" : "no_food"
    c_bucket = cursor_dist < 150 ? (cursor_speed < 135 ? "calm_hand" : "fast_hand") : "no_hand"
    b_bucket =
      if @learner.friendship > 0.68    then "bonded"
      elsif @learner.friendship > 0.35 then "warming"
      else                                  "wary"
      end

    [h_bucket, e_bucket, f_bucket, c_bucket, b_bucket].join("|")
  end

  def update(dt, world, cursor_x, cursor_y, cursor_speed, now_sec)
    effort = (Math.hypot(@vx, @vy) / 145.0).clamp(0.0, 1.2)

    # 1. Coupled Hunger & Energy Metabolism
    hunger_delta = Settings::BASE_METABOLISM + (effort * Settings::ACTIVE_METABOLISM)
    @hunger = (@hunger + dt * hunger_delta).clamp(0.0, 1.0)

    fatigue_delta = (effort**1.3) * Settings::SWIM_FATIGUE_RATE
    @energy = (@energy - dt * fatigue_delta).clamp(0.0, 1.0)

    # 2. Check startle reflex & continuous bond dynamics
    cursor_dist = Math.hypot(cursor_x - @x, cursor_y - @y)
    startled    = cursor_dist < 105.0 && cursor_speed > 270.0

    update_continuous_bond(dt, cursor_dist, cursor_speed, startled)

    # 3. Reinforcement learning step
    next_state = observe(world, cursor_x, cursor_y, cursor_speed)
    if @state != "waking_up"
      reward = compute_reward(world, cursor_x, cursor_y, cursor_speed)
      @learner.learn(@state, @last_action, reward, next_state)
    end

    # 4. Action selection (with biological overrides for survival/startle)
    @decision_timer -= dt
    if startled
      @last_action    = :seek_cave
      @decision_timer = 0.75
      @status_note    = "Startled by rapid movement!"
    elsif @energy < 0.16
      @last_action    = :seek_cave
      @decision_timer = 0.60
      @status_note    = "Too exhausted — retreating to cave"
    elsif @hunger > 0.75 && world.foods.any? { |f| !f.eaten }
      @last_action    = :forage
      @decision_timer = 0.45
      @status_note    = "Rushing to food!"
    elsif @decision_timer <= 0.0
      @decision_timer = Settings::DECISION_INTERVAL
      @state          = next_state
      @last_action    = @learner.choose_action(@state)
      @status_note    = describe_action(@last_action, world)
    end

    tx, ty, speed = target_for_action(@last_action, world, cursor_x, cursor_y, now_sec)
    steer_towards(tx, ty, speed, dt, world.bounds)
    interact_with_world(world, dt)
    update_animation(dt)
  end

  def mood_glyph(cursor_x, cursor_y, cursor_speed)
    cursor_dist = Math.hypot(cursor_x - @x, cursor_y - @y)
    return "!!"  if cursor_dist < 105 && cursor_speed > 260
    return "<3"  if @learner.friendship > 0.65 && cursor_dist < 130 && cursor_speed < 130
    return "zZz" if @last_action == :seek_cave && @energy < 0.65
    return ".oO" if @hunger > 0.68
    return "♪"   if @learner.friendship > 0.55 && @energy > 0.65
    "~"
  end

  private

  def update_continuous_bond(dt, cursor_dist, cursor_speed, startled)
    if startled
      @learner.adjust_bond(-0.18 * dt)
    elsif cursor_dist < 125.0 && cursor_speed < 110.0
      # Calm presence near the fish slowly builds trust
      @learner.adjust_bond(0.018 * dt)
    end

    # Severe neglect (starving for long periods) slowly erodes trust
    if @hunger > 0.88
      @learner.adjust_bond(-0.008 * dt)
    end
  end

  def describe_action(action, world)
    case action
    when :forage
      world.foods.any? ? "Chasing falling food" : "Checking your usual feeding spot"
    when :seek_leaf
      "Grazing & resting in the sea leaves"
    when :seek_cave
      "Resting inside the stone cave"
    when :approach_cursor
      @learner.friendship < 0.35 ? "Observing you from a safe distance" : "Swimming up to greet you"
    else
      "Cruising calmly across the tank"
    end
  end

  def update_animation(dt)
    @facing = :right if @vx > 5.0
    @facing = :left  if @vx < -5.0
    swim_speed = Math.hypot(@vx, @vy)
    @anim_timer += dt * (1.4 + swim_speed / 42.0)
    if @anim_timer >= 0.32
      @anim_timer = 0.0
      @anim_frame = (@anim_frame + 1) % 2
    end
  end

  def target_for_action(action, world, cursor_x, cursor_y, now_sec)
    # Scale max speed by available energy so a tired fish visibly slows down
    energy_scale = 0.55 + (@energy * 0.45)

    case action
    when :forage
      food = world.foods.reject(&:eaten).min_by { |f| Math.hypot(f.x - @x, f.y - @y) }
      return [food.x, food.y, 150.0 * energy_scale] if food
      [@learner.preferred_food_x, @learner.preferred_food_y, 95.0 * energy_scale]
    when :seek_leaf
      leaf = world.props.select { |p| p.kind == :leaf }.min_by { |p| Math.hypot(p.x - @x, p.y - @y) }
      leaf ? [leaf.x, leaf.y - 28.0, 80.0 * energy_scale] : [@x, @y, 50.0]
    when :seek_cave
      cave = world.props.find { |p| p.kind == :cave }
      cave ? [cave.x, cave.y - 8.0, 100.0] : [@x, @y, 55.0]
    when :approach_cursor
      # If there is a recent glass-tap ripple, inspect it if curious/bonded
      ripple = world.ripples.last
      target_x = ripple ? ripple.x : cursor_x
      target_y = ripple ? ripple.y : cursor_y

      if @learner.friendship < 0.32
        dx = @x - target_x
        dy = @y - target_y
        dist = [Math.hypot(dx, dy), 1.0].max
        [target_x + (dx / dist) * 145.0, target_y + (dy / dist) * 145.0, 85.0 * energy_scale]
      else
        [target_x, target_y, 105.0 * energy_scale]
      end
    else # :patrol
      cx = world.width * 0.48
      cy = world.height * 0.50
      rx = world.width * 0.30
      ry = world.height * 0.22
      [cx + Math.cos(now_sec * 0.75) * rx,
       cy + Math.sin(now_sec * 1.15) * ry, 78.0 * energy_scale]
    end
  end

  def steer_towards(tx, ty, max_speed, dt, bounds)
    dx = tx - @x
    dy = ty - @y
    dist = Math.hypot(dx, dy)
    if dist > 3.0
      desired_vx = (dx / dist) * max_speed
      desired_vy = (dy / dist) * max_speed
      @vx += (desired_vx - @vx) * [dt * 3.8, 1.0].min
      @vy += (desired_vy - @vy) * [dt * 3.8, 1.0].min
    end

    @x = (@x + @vx * dt).clamp(bounds[:left], bounds[:right])
    @y = (@y + @vy * dt).clamp(bounds[:top],  bounds[:bottom])
  end

  def interact_with_world(world, dt)
    # Eating food pellets
    world.foods.each do |f|
      next if f.eaten
      if Math.hypot(f.x - @x, f.y - @y) < 26.0
        f.eaten = true
        # Feeding when hungry builds stronger bond than overfeeding when already full
        appetite_bonus = 0.03 + (@hunger * 0.06)
        @learner.adjust_bond(appetite_bonus)

        @hunger = (@hunger - 0.34).clamp(0.0, 1.0)
        @energy = (@energy + 0.16).clamp(0.0, 1.0)
        @status_note = "Noms! Ate a food pellet (+Bond)"
      end
    end

    # Recovering energy in cave or sea leaves (slower if starving)
    starvation_penalty = @hunger > 0.75 ? 0.55 : 1.0
    world.props.each do |p|
      next unless Math.hypot(p.x - @x, p.y - @y) < p.radius
      if p.kind == :cave
        @energy = (@energy + dt * Settings::CAVE_REST_RATE * starvation_penalty).clamp(0.0, 1.0)
        # Slow down inside the cave so it looks like it is resting
        @vx *= (1.0 - dt * 2.5).clamp(0.0, 1.0)
        @vy *= (1.0 - dt * 2.5).clamp(0.0, 1.0)
      elsif p.kind == :leaf
        @energy = (@energy + dt * Settings::LEAF_REST_RATE * starvation_penalty).clamp(0.0, 1.0)
        # Gentle nibbling on sea leaves takes the edge off extreme starvation
        @hunger = (@hunger - dt * 0.005).clamp(0.25, 1.0) if @hunger > 0.50
      end
    end
  end

  def compute_reward(world, cursor_x, cursor_y, cursor_speed)
    reward = 0.0

    # Reward foraging when hungry or when food is present
    if @last_action == :forage
      near_food = world.foods.any? { |f| !f.eaten && Math.hypot(f.x - @x, f.y - @y) < 90.0 }
      reward += near_food ? (0.45 + @hunger * 0.55) : (@hunger > 0.55 ? 0.15 : -0.10)
    end

    # Reward approaching a calm cursor or glass tap
    cursor_dist = Math.hypot(cursor_x - @x, cursor_y - @y)
    if @last_action == :approach_cursor && cursor_dist < 110.0
      reward += cursor_speed < 130.0 ? (0.50 + @learner.friendship * 0.45) : -0.95
    end

    # Reward resting in the cave when tired
    if @last_action == :seek_cave
      in_cave = world.props.any? { |p| p.kind == :cave && Math.hypot(p.x - @x, p.y - @y) < p.radius }
      if in_cave
        reward += @energy < 0.55 ? 0.70 : 0.10
      end
    end

    # Reward visiting sea leaves when moderately tired or peckish
    if @last_action == :seek_leaf
      in_leaf = world.props.any? { |p| p.kind == :leaf && Math.hypot(p.x - @x, p.y - @y) < p.radius }
      reward += 0.40 if in_leaf && (@energy < 0.75 || @hunger > 0.45)
    end

    reward
  end
end