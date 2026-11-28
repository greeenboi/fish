# lib/fish.rb
require_relative "../config/settings"

class Fish
  attr_reader :x, :y, :vx, :vy, :facing, :anim_frame,
              :hunger, :energy, :curiosity, :last_action, :state, :learner

  def initialize(x, y, learner)
    @x              = x
    @y              = y
    @vx             = 25.0
    @vy             = 0.0
    @facing         = :right
    @hunger         = 0.35
    @energy         = 0.85
    @curiosity      = 0.40
    @learner        = learner
    @decision_timer = 0.0
    @anim_timer     = 0.0
    @anim_frame     = 0
    @state          = "init"
    @last_action    = :patrol
  end

  def observe(world, cursor_x, cursor_y, cursor_speed, now_sec)
    nearest_food = world.foods.reject(&:eaten).min_by { |f| Math.hypot(f.x - @x, f.y - @y) }
    food_dist    = nearest_food ? Math.hypot(nearest_food.x - @x, nearest_food.y - @y) : 999.0
    cursor_dist  = Math.hypot(cursor_x - @x, cursor_y - @y)
    novel_prop   = world.props.any? { |p| (now_sec - p.created_at) < Settings::NOVELTY_WINDOW }

    h_bucket = @hunger > 0.65 ? "hungry" : (@hunger > 0.3 ? "peckish" : "full")
    e_bucket = @energy < 0.35 ? "tired" : "active"
    f_bucket = food_dist < 160 ? "food_near" : "no_food"
    c_bucket = cursor_dist < 140 ? (cursor_speed < 130 ? "calm_hand" : "fast_hand") : "far_hand"
    b_bucket = @learner.friendship > 0.65 ? "friend" : (@learner.friendship > 0.35 ? "curious" : "shy")
    n_bucket = novel_prop ? "new_prop" : "familiar"

    [h_bucket, e_bucket, f_bucket, c_bucket, b_bucket, n_bucket].join("|")
  end

  def update(dt, world, cursor_x, cursor_y, cursor_speed, now_sec)
    @hunger    = (@hunger + dt * Settings::HUNGER_RATE).clamp(0.0, 1.0)
    @curiosity = (@curiosity + dt * Settings::CURIOSITY_RATE).clamp(0.0, 1.0)

    cursor_dist = Math.hypot(cursor_x - @x, cursor_y - @y)
    startled    = cursor_dist < 95.0 && cursor_speed > 260.0

    next_state = observe(world, cursor_x, cursor_y, cursor_speed, now_sec)
    if @state != "init"
      reward = compute_reward(world, cursor_x, cursor_y, cursor_speed, now_sec)
      @learner.learn(@state, @last_action, reward, next_state)
    end

    @decision_timer -= dt
    if startled
      @last_action    = :seek_cave
      @decision_timer = 0.6
    elsif @decision_timer <= 0.0
      @decision_timer = Settings::DECISION_INTERVAL
      @state          = next_state
      @last_action    = @learner.choose_action(@state)
    end

    tx, ty, speed = target_for_action(@last_action, world, cursor_x, cursor_y, now_sec)
    steer_towards(tx, ty, speed, dt, world.bounds)
    interact_with_world(world, dt, now_sec)
    update_animation(dt)
  end

  def mood_glyph(cursor_x, cursor_y, cursor_speed)
    cursor_dist = Math.hypot(cursor_x - @x, cursor_y - @y)
    return "!"   if cursor_dist < 100 && cursor_speed > 220
    return "♥"   if @last_action == :approach_cursor && @learner.friendship > 0.5 && cursor_dist < 110
    return "zZz" if @last_action == :seek_cave && @energy < 0.5
    return ".oO" if @hunger > 0.65
    return "?"   if @last_action == :inspect_new
    "~"
  end

  private

  def update_animation(dt)
    @facing = :right if @vx > 6.0
    @facing = :left  if @vx < -6.0
    swim_speed = Math.hypot(@vx, @vy)
    @anim_timer += dt * (1.5 + swim_speed / 45.0)
    if @anim_timer >= 0.35
      @anim_timer = 0.0
      @anim_frame = (@anim_frame + 1) % 2
    end
  end

  def target_for_action(action, world, cursor_x, cursor_y, now_sec)
    case action
    when :forage
      food = world.foods.reject(&:eaten).min_by { |f| Math.hypot(f.x - @x, f.y - @y) }
      return [food.x, food.y, 135.0] if food
      [@learner.preferred_food_x, @learner.preferred_food_y, 90.0]
    when :seek_leaf
      leaf = world.props.select { |p| p.kind == :leaf }.min_by { |p| Math.hypot(p.x - @x, p.y - @y) }
      leaf ? [leaf.x, leaf.y - 18, 75.0] : [@x, @y, 50.0]
    when :seek_cave
      cave = world.props.select { |p| p.kind == :cave }.min_by { |p| Math.hypot(p.x - @x, p.y - @y) }
      cave ? [cave.x, cave.y + 4, 95.0] : [@x, @y, 55.0]
    when :inspect_new
      newest = world.props.min_by { |p| now_sec - p.created_at }
      if newest && (now_sec - newest.created_at) < Settings::NOVELTY_WINDOW
        [newest.x, newest.y - 12, 95.0]
      else
        [@x + Math.cos(now_sec) * 60, @y, 65.0]
      end
    when :approach_cursor
      if @learner.friendship < 0.3
        dx = @x - cursor_x
        dy = @y - cursor_y
        dist = [Math.hypot(dx, dy), 1.0].max
        [cursor_x + (dx / dist) * 145.0, cursor_y + (dy / dist) * 145.0, 85.0]
      else
        [cursor_x, cursor_y, 100.0]
      end
    else # :patrol
      [450.0 + Math.cos(now_sec * 0.9) * 230.0,
       290.0 + Math.sin(now_sec * 1.3) * 95.0, 75.0]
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

    effort = Math.hypot(@vx, @vy) / 140.0
    @energy = (@energy - dt * 0.018 * effort).clamp(0.0, 1.0)
  end

  def interact_with_world(world, dt, now_sec)
    world.foods.each do |f|
      next if f.eaten
      if Math.hypot(f.x - @x, f.y - @y) < 24.0
        f.eaten = true
        @hunger = (@hunger - 0.35).clamp(0.0, 1.0)
        @energy = (@energy + 0.15).clamp(0.0, 1.0)
      end
    end

    world.props.each do |p|
      next unless Math.hypot(p.x - @x, p.y - @y) < p.radius
      if p.kind == :cave
        @energy = (@energy + dt * 0.14).clamp(0.0, 1.0)
      elsif p.kind == :leaf
        @energy = (@energy + dt * 0.07).clamp(0.0, 1.0)
      end
      if (now_sec - p.created_at) < Settings::NOVELTY_WINDOW
        @curiosity = (@curiosity - dt * 0.15).clamp(0.0, 1.0)
      end
    end
  end

  def compute_reward(world, cursor_x, cursor_y, cursor_speed, now_sec)
    reward = 0.0
    if @last_action == :forage && world.foods.any? { |f| !f.eaten && Math.hypot(f.x - @x, f.y - @y) < 65.0 }
      reward += 0.65
    end

    cursor_dist = Math.hypot(cursor_x - @x, cursor_y - @y)
    if @last_action == :approach_cursor && cursor_dist < 95.0
      reward += cursor_speed < 125.0 ? 0.8 : -0.9
    end

    if @energy < 0.40 && @last_action == :seek_cave &&
       world.props.any? { |p| p.kind == :cave && Math.hypot(p.x - @x, p.y - @y) < p.radius }
      reward += 0.55
    end

    if @last_action == :inspect_new &&
       world.props.any? { |p| (now_sec - p.created_at) < Settings::NOVELTY_WINDOW && Math.hypot(p.x - @x, p.y - @y) < p.radius }
      reward += 0.50
    end

    reward
  end
end