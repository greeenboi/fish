# lib/world_items.rb
require_relative "../config/settings"

FoodItem   = Struct.new(:x, :y, :vy, :eaten, keyword_init: true)
PropItem   = Struct.new(:kind, :x, :y, :radius, :created_at, keyword_init: true)
BubbleItem = Struct.new(:x, :y, :vy, :glyph, keyword_init: true)

class TankWorld
  attr_reader :foods, :props, :bubbles, :bounds

  def initialize(now_sec = 0.0)
    @bounds  = Settings::TANK_BOUNDS
    @foods   = []
    @bubbles = []
    @props   = [
      PropItem.new(kind: :leaf, x: 200.0, y: @bounds[:bottom],       radius: 55.0, created_at: now_sec - 30.0),
      PropItem.new(kind: :cave, x: 680.0, y: @bounds[:bottom] + 8.0, radius: 65.0, created_at: now_sec - 30.0)
    ]
    @bubble_timer = 0.0
  end

  def clamp_to_tank(x, y)
    [
      x.clamp(@bounds[:left], @bounds[:right]),
      y.clamp(@bounds[:top],  @bounds[:bottom])
    ]
  end

  def drop_food(x, y)
    cx, cy = clamp_to_tank(x, y)
    @foods << FoodItem.new(x: cx, y: cy, vy: 32.0, eaten: false)
    [cx, cy]
  end

  def add_leaf(x, now_sec)
    cx, _ = clamp_to_tank(x, @bounds[:bottom])
    @props << PropItem.new(kind: :leaf, x: cx, y: @bounds[:bottom], radius: 55.0, created_at: now_sec)
  end

  def add_cave(x, now_sec)
    cx, _ = clamp_to_tank(x, @bounds[:bottom])
    @props << PropItem.new(kind: :cave, x: cx, y: @bounds[:bottom] + 8.0, radius: 65.0, created_at: now_sec)
  end

  def clear_props!
    @props.clear
  end

  def update(dt, now_sec, fish_x, fish_y)
    # Sink uneaten food
    @foods.each do |f|
      next if f.eaten
      f.y = (f.y + f.vy * dt).clamp(@bounds[:top], @bounds[:bottom] + 12.0)
    end
    @foods.reject!(&:eaten)

    # Spawn ambient bubbles from the fish
    @bubble_timer -= dt
    if @bubble_timer <= 0.0
      @bubble_timer = rand(0.4..0.9)
      @bubbles << BubbleItem.new(
        x: fish_x + rand(-10..10),
        y: fish_y - 10.0,
        vy: rand(22.0..38.0),
        glyph: %w[. o O].sample
      )
    end

    # Float bubbles upward
    @bubbles.each do |bub|
      bub.y -= bub.vy * dt
      bub.x += Math.sin(now_sec * 3.0 + bub.y * 0.05) * 12.0 * dt
    end
    @bubbles.reject! { |bub| bub.y < @bounds[:top] }
  end
end