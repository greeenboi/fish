# lib/ascii_renderer.rb
require "gosu"
require_relative "../config/settings"

class AsciiRenderer
  attr_reader :cell_w, :cell_h

  def initialize(font_size = Settings::FONT_SIZE)
    @font   = Gosu::Font.new(font_size, name: Gosu.default_font_name)
    @cell_w = @font.text_width("M").to_f
    @cell_h = font_size.to_f
  end

  def render_scene(world:, fish:, learner:, mouse_x:, mouse_y:, cursor_speed:, now_sec:)
    draw_hud(fish, learner)
    draw_tank_frame(now_sec)
    draw_props(world.props, now_sec)
    draw_foods(world.foods)
    draw_bubbles(world.bubbles)
    draw_habit_marker(learner)
    draw_fish(fish, mouse_x, mouse_y, cursor_speed)
    draw_cursor(mouse_x, mouse_y, cursor_speed)
  end

  private

  def text(str, x, y, color = Gosu::Color::WHITE, z = 1)
    @font.draw_text(str, x.round, y.round, z, 1.0, 1.0, color)
  end

  def sprite(lines, cx, cy, color = Gosu::Color::WHITE, z = 2)
    max_len = lines.map(&:length).max || 0
    total_w = max_len * @cell_w
    total_h = lines.length * @cell_h
    start_x = cx - (total_w / 2.0)
    start_y = cy - (total_h / 2.0)

    lines.each_with_index do |line, idx|
      text(line, start_x, start_y + idx * @cell_h, color, z)
    end
  end

  def progress_bar(value, slots = 10)
    v = value.clamp(0.0, 1.0)
    filled = (v * slots).round
    empty  = slots - filled
    "[#{'#' * filled}#{'-' * empty}] #{(v * 100).round.to_s.rjust(3)}%"
  end

  def draw_hud(fish, learner)
    c_green = Gosu::Color.argb(0xff_66ff99)
    c_white = Gosu::Color.argb(0xff_dceefb)
    c_amber = Gosu::Color.argb(0xff_ffd166)

    border = "+" + ("-" * 86) + "+"
    line1  = sprintf(
      "| HUNGER: %-18s  ENERGY: %-18s  BOND: %-20s |",
      progress_bar(fish.hunger), progress_bar(fish.energy), progress_bar(learner.friendship)
    )
    line2  = sprintf(
      "| ACTION: %-16s  STATE: %-51s |",
      fish.last_action.to_s.upcase, fish.state.to_s[0, 51]
    )
    line3  = "| CONTROLS: [1/Click] Drop Food  [2] Add Sea Leaf  [3] Add Cave  [C] Clear  [R] Reset  |"

    text(border, 16, 10, c_green, 5)
    text(line1,  16, 28, c_white, 5)
    text(line2,  16, 46, c_amber, 5)
    text(line3,  16, 64, c_white, 5)
    text(border, 16, 82, c_green, 5)
  end

  def draw_tank_frame(now_sec)
    c_water = Gosu::Color.argb(0xff_38a3a5)
    c_frame = Gosu::Color.argb(0xff_57cc99)
    c_sand  = Gosu::Color.argb(0xff_d4a373)

    phase     = (now_sec * 3).to_i % 2
    wave_unit = phase.zero? ? "~^~_" : "_~^~"
    surface   = "|" + (wave_unit * 21)[0, 86] + "|"
    text(surface, 16, 118, c_water, 1)

    (136..514).step(18) do |y|
      text("|", 16, y, c_frame, 1)
      text("|", 16 + 87 * @cell_w, y, c_frame, 1)
    end

    sand_top = "|" + ("._~.,.~_." * 10)[0, 86] + "|"
    pebbles  = "|" + ("o.O.o..o.O.o..o." * 6)[0, 86] + "|"
    bottom   = "+" + ("=" * 86) + "+"

    text(sand_top, 16, 518, c_sand, 2)
    text(pebbles,  16, 536, c_sand, 2)
    text(bottom,   16, 554, c_frame, 2)
  end

  def draw_props(props, now_sec)
    c_leaf = Gosu::Color.argb(0xff_52b788)
    c_cave = Gosu::Color.argb(0xff_adb5bd)

    props.each_with_index do |p, idx|
      if p.kind == :leaf
        sway  = ((now_sec * 2.0 + idx).to_i % 2).zero?
        stalk = sway ? [
          "  ( )  ",
          "   ) ( ",
          "  ( )  ",
          "   |   ",
          "  /|\\  "
        ] : [
          "   ) ( ",
          "  ( )  ",
          "   ) ( ",
          "   |   ",
          "  /|\\  "
        ]
        sprite(stalk, p.x, p.y - 12, c_leaf, 2)
      else
        cave_art = [
          "  .-----.  ",
          " / ~~~~~ \\ ",
          "|  /   \\  |",
          "| |DARK | |",
          "|_|_____|_|"
        ]
        sprite(cave_art, p.x, p.y - 10, c_cave, 2)
      end
    end
  end

  def draw_foods(foods)
    c_food = Gosu::Color.argb(0xff_ff9f1c)
    foods.each { |f| sprite(["(*)"], f.x, f.y, c_food, 3) }
  end

  def draw_bubbles(bubbles)
    c_bub = Gosu::Color.argb(0xaa_90e0ef)
    bubbles.each { |b| sprite([b.glyph], b.x, b.y, c_bub, 2) }
  end

  def draw_habit_marker(learner)
    c_mem = Gosu::Color.argb(0x55_ffd166)
    sprite([".-.", "|f|", "'-'"], learner.preferred_food_x, learner.preferred_food_y, c_mem, 1)
  end

  def draw_fish(fish, mouse_x, mouse_y, cursor_speed)
    color =
      if fish.learner.friendship > 0.65
        Gosu::Color.argb(0xff_ff80df)
      elsif fish.hunger > 0.7
        Gosu::Color.argb(0xff_ffaa33)
      else
        Gosu::Color.argb(0xff_55ffff)
      end

    eye = fish.energy < 0.28 ? "-" : "o"
    body =
      if fish.facing == :right
        fish.anim_frame.zero? ? "><(((($#{eye}>" : ">}(((($#{eye}>"
      else
        fish.anim_frame.zero? ? "<#{eye}$))))><" : "<#{eye}$))))}<"
      end

    mood = fish.mood_glyph(mouse_x, mouse_y, cursor_speed)
    sprite(["   #{mood}   ", body], fish.x, fish.y, color, 4)
  end

  def draw_cursor(mouse_x, mouse_y, cursor_speed)
    calm  = cursor_speed < 130.0
    color = calm ? Gosu::Color.argb(0xff_80ffdb) : Gosu::Color.argb(0xff_ff4d6d)
    glyph = calm ? [
      " .+. ",
      "( o )",
      " '+' "
    ] : [
      " \\!/ ",
      "--*--",
      " /!\\ "
    ]
    sprite(glyph, mouse_x, mouse_y, color, 6)
  end
end