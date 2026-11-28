# lib/world_items.rb
require_relative "../config/settings"

FoodItem   = Struct.new(:x, :y, :vy, :eaten, keyword_init: true)
PropItem   = Struct.new(:kind, :x, :y, :radius, keyword_init: true)
BubbleItem = Struct.new(:x, :y, :vy, :glyph, keyword_init: true)
RippleItem = Struct.new(:x, :y, :age, :max_age, keyword_init: true)

class TankWorld
  attr_reader :width, :height, :bounds, :foods, :props, :bubbles, :ripples

  def initialize(width, height)
    @width   = width
    @height  = height
    @bounds  = {
      left:   48.0,
      right:  width - 48.0,
      top:    72.0,
      bottom: height - 76.0
    }.freeze

    @foods   = []
    @bubbles = []
    @ripples = []

    # Permanent natural habitat scaled to tank width/height
    floor_y = @bounds[:bottom]
    @props = [
      PropItem.new(kind: :leaf, x: width * 0.16, y: floor_y,       radius: 62.0),
      PropItem.new(kind: :leaf, x: width * 0.28, y: floor_y + 4.0, radius: 58.0),
      PropItem.new(kind: :leaf, x: width * 0.52, y: floor_y,       radius: 56.0),
      PropItem.new(kind: :cave, x: width * 0.75, y: floor_y + 6.0, radius: 78.0),
      PropItem.new(kind: :leaf, x: width * 0.82, y: floor_y,       radius: 56.0),
      PropItem.new(kind: :leaf, x: width * 0.93, y: floor_y + 3.0, radius: 56.0)
    ].freeze

    @bubble_timer = 0.1
  end

  def clamp_to_tank(x, y)
    [
      x.clamp(@bounds[:left], @bounds[:right]),
      y.clamp(@bounds[:top],  @bounds[:bottom])
    ]
  end

  def drop_food(x, y)
    cx, cy = clamp_to_tank(x, y)
    @foods << FoodItem.new(x: cx, y: cy, vy: rand(26.0..35.0), eaten: false)
    [cx, cy]
  end

  def add_ripple(x, y)
    cx, cy = clamp_to_tank(x, y)
    @ripples << RippleItem.new(x: cx, y: cy, age: 0.0, max_age: 1.4)
    [cx, cy]
  end

  def update(dt, now_sec, fish_x, fish_y)
    # Sink food and let uneaten pellets settle on the sand for a bit
    @foods.each do |f|
      next if f.eaten
      if f.y < @bounds[:bottom] + 6.0
        f.y = (f.y + f.vy * dt).clamp(@bounds[:top], @bounds[:bottom] + 6.0)
      end
    end
    @foods.reject!(&:eaten)

    # Update glass-tap ripples
    @ripples.each { |r| r.age += dt }
    @ripples.reject! { |r| r.age >= r.max_age }

    # Spawn bubbles from fish and kelp
    @bubble_timer -= dt
    if @bubble_timer <= 0.0
      @bubble_timer = rand(0.35..0.85)
      source_x = rand < 0.65 ? fish_x + rand(-8..8) : @props.first.x + rand(-14..14)
      source_y = rand < 0.65 ? fish_y - 10.0 : @bounds[:bottom] - 30.0
      @bubbles << BubbleItem.new(
        x: source_x,
        y: source_y,
        vy: rand(24.0..40.0),
        glyph: %w[. o O °].sample
      )
    end

    @bubbles.each do |bub|
      bub.y -= bub.vy * dt
      bub.x += Math.sin(now_sec * 3.0 + bub.y * 0.05) * 14.0 * dt
    end
    @bubbles.reject! { |bub| bub.y < @bounds[:top] }
  end
end