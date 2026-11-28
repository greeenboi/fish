# lib/tank_window.rb
require "gosu"
require_relative "../config/settings"
require_relative "ipc_bus"
require_relative "world_items"
require_relative "habit_learner"
require_relative "fish"
require_relative "ascii_renderer"

class TankWindow < Gosu::Window
  def initialize
    w, h = Settings.detect_tank_dimensions
    super(w, h, false)
    self.caption = "Window 1 — ASCII Fish Tank Habitat"

    @renderer   = AsciiRenderer.new
    @world      = TankWorld.new(w, h)
    @learner    = HabitLearner.new(w, h)
    @fish       = Fish.new(@world, @learner)
    @ipc        = IpcNode.new(Settings::TANK_CMD_PORT, Settings::CONTROL_STATE_PORT)
    @show_habit = true

    @prev_mouse_x   = mouse_x
    @prev_mouse_y   = mouse_y
    @cursor_speed   = 0.0
    @last_tick      = Gosu.milliseconds
    @telemetry_tick = 0.0
  end

  def needs_cursor?
    false
  end

  def button_down(id)
    case id
    when Gosu::MS_LEFT, Gosu::KB_1
      fx, fy = @world.drop_food(mouse_x, mouse_y)
      @learner.record_food_drop(fx, fy)
    when Gosu::MS_RIGHT, Gosu::KB_G
      @world.add_ripple(mouse_x, mouse_y)
    when Gosu::KB_H
      @show_habit = !@show_habit
    when Gosu::KB_ESCAPE
      shutdown_cleanly
    end
  end

  def close
    shutdown_cleanly
    super
  end

  def update
    now_ms     = Gosu.milliseconds
    dt         = [(now_ms - @last_tick) / 1000.0, 0.05].min
    @last_tick = now_ms
    now_sec    = now_ms / 1000.0

    @cursor_speed = Math.hypot(mouse_x - @prev_mouse_x, mouse_y - @prev_mouse_y) / [dt, 0.001].max
    @prev_mouse_x = mouse_x
    @prev_mouse_y = mouse_y

    process_control_window_commands

    @world.update(dt, now_sec, @fish.x, @fish.y)
    @fish.update(dt, @world, mouse_x, mouse_y, @cursor_speed, now_sec)

    # Broadcast live telemetry to Window 2 (Control Window) at ~30 Hz
    @telemetry_tick -= dt
    if @telemetry_tick <= 0.0
      @telemetry_tick = 0.033
      broadcast_telemetry
    end
  end

  def draw
    @renderer.render_tank(
      world:        @world,
      fish:         @fish,
      learner:      @learner,
      mouse_x:      mouse_x,
      mouse_y:      mouse_y,
      cursor_speed: @cursor_speed,
      now_sec:      Gosu.milliseconds / 1000.0,
      show_habit:   @show_habit
    )
  end

  private

  def process_control_window_commands
    @ipc.poll_messages.each do |msg|
      case msg[:cmd]
      when "drop_food"
        # Drop near learned habit spot with slight natural scatter
        tx = @learner.preferred_food_x + rand(-35.0..35.0)
        ty = @world.bounds[:top] + 18.0
        @world.drop_food(tx, ty)
      when "drop_pinch"
        3.times do
          tx = @learner.preferred_food_x + rand(-55.0..55.0)
          ty = @world.bounds[:top] + rand(12.0..32.0)
          @world.drop_food(tx, ty)
        end
      when "tap_glass"
        rx = @world.width * rand(0.30..0.70)
        ry = @world.height * rand(0.35..0.65)
        @world.add_ripple(rx, ry)
      when "toggle_habit"
        @show_habit = !@show_habit
      when "quit"
        shutdown_cleanly
      end
    end
  end

  def broadcast_telemetry
    @ipc.send_msg({
      temperament: @learner.temperament,
      hunger:      @fish.hunger.round(3),
      energy:      @fish.energy.round(3),
      bond:        @learner.friendship.round(3),
      action:      @fish.last_action,
      state:       @fish.state,
      note:        @fish.status_note,
      food_count:  @world.foods.count,
      show_habit:  @show_habit,
      q_values:    @learner.q_snapshot_for(@fish.state)
    })
  end

  def shutdown_cleanly
    @learner.save_memory(@fish.hunger, @fish.energy)
    @ipc.send_msg({ cmd: "shutdown" })
    @ipc.close
    close!
  end
end