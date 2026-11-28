# lib/tank_window.rb
require "gosu"
require_relative "../config/settings"
require_relative "world_items"
require_relative "habit_learner"
require_relative "fish"
require_relative "ascii_renderer"

class TankWindow < Gosu::Window
  def initialize
    super(Settings::WINDOW_WIDTH, Settings::WINDOW_HEIGHT, false)
    self.caption = "ASCII Fish Tank Sandbox (Gosu)"

    now_sec    = Gosu.milliseconds / 1000.0
    @renderer  = AsciiRenderer.new
    @learner   = HabitLearner.new
    @world     = TankWorld.new(now_sec)
    @fish      = Fish.new(450.0, 300.0, @learner)

    @prev_mouse_x = mouse_x
    @prev_mouse_y = mouse_y
    @cursor_speed = 0.0
    @last_tick    = Gosu.milliseconds
  end

  def needs_cursor?
    false
  end

  def button_down(id)
    now_sec = Gosu.milliseconds / 1000.0

    case id
    when Gosu::KB_1, Gosu::MS_LEFT
      fx, fy = @world.drop_food(mouse_x, mouse_y)
      @learner.record_food_drop(fx, fy)
    when Gosu::KB_2
      @world.add_leaf(mouse_x, now_sec)
    when Gosu::KB_3
      @world.add_cave(mouse_x, now_sec)
    when Gosu::KB_C
      @world.clear_props!
    when Gosu::KB_R
      @learner.reset_memory!
    when Gosu::KB_ESCAPE
      @learner.save_memory
      close
    end
  end

  def close
    @learner.save_memory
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

    @world.update(dt, now_sec, @fish.x, @fish.y)
    @fish.update(dt, @world, mouse_x, mouse_y, @cursor_speed, now_sec)
  end

  def draw
    @renderer.render_scene(
      world:        @world,
      fish:         @fish,
      learner:      @learner,
      mouse_x:      mouse_x,
      mouse_y:      mouse_y,
      cursor_speed: @cursor_speed,
      now_sec:      Gosu.milliseconds / 1000.0
    )
  end
end