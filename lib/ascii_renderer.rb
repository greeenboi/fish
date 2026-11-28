# lib/ascii_renderer.rb
require "gosu"
require_relative "../config/settings"

class AsciiRenderer
  attr_reader :cell_w, :cell_h

  # Common monospace fonts across macOS, Windows, and Linux
  MONO_FONTS = ["Menlo", "Monaco", "Consolas", "Courier New", "DejaVu Sans Mono", "Liberation Mono"].freeze

  def initialize(font_size = Settings::FONT_SIZE)
    font_name = MONO_FONTS.first || Gosu.default_font_name
    @font   = Gosu::Font.new(font_size, name: font_name)
    @cell_w = [@font.text_width("M").to_f, 9.0].max
    @cell_h = font_size.to_f
  end

  def render_tank(world:, fish:, learner:, mouse_x:, mouse_y:, cursor_speed:, now_sec:, show_habit:)
    cols = ((world.width - 32) / @cell_w).to_i

    draw_top_banner(world, fish, learner, cols)
    draw_tank_frame(world, now_sec, cols)
    draw_props(world, world.props, now_sec)
    draw_habit_marker(learner) if show_habit
    draw_ripples(world.ripples)
    draw_foods(world.foods)
    draw_bubbles(world.bubbles)
    draw_fish(fish, mouse_x, mouse_y, cursor_speed)
    draw_cursor(mouse_x, mouse_y, cursor_speed)
  end

  private

  def text(str, x, y, color = Gosu::Color::WHITE, z = 1)
    @font.draw_text(str, x.round, y.round, z, 1.0, 1.0, color)
  end

  # Standard multi-line sprite centered at (cx, cy)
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

  # Strict column-locked ASCII renderer: draws each non-space glyph in its exact
  # (col * @cell_w) slot so multi-line ASCII structures (like castles/kelp) never skew
  def grid_sprite(lines, cx, bottom_y, color = Gosu::Color::WHITE, z = 2)
    max_len = lines.map(&:length).max || 0
    total_w = max_len * @cell_w
    total_h = lines.length * @cell_h
    start_x = cx - (total_w / 2.0)
    start_y = bottom_y - total_h

    lines.each_with_index do |line, row_idx|
      y = start_y + row_idx * @cell_h
      line.chars.each_with_index do |ch, col_idx|
        next if ch == " "
        x = start_x + col_idx * @cell_w
        @font.draw_text(ch, x.round, y.round, z, 1.0, 1.0, color)
      end
    end
  end

  def FitCharsToWidth(pattern, target_px)
    str = pattern * ((target_px / [@font.text_width(pattern), 1].max).to_i + 2)
    str = str[0...-1] while str.length > 1 && @font.text_width(str) > target_px
    str
  end

  def draw_top_banner(world, fish, learner, _cols)
    c_frame = Gosu::Color.argb(0xff_57cc99)
    c_text  = Gosu::Color.argb(0xff_dceefb)

    target_inner_px = world.width - 48
    eq_fill = FitCharsToWidth("=", target_inner_px)
    right_x = 16 + @font.text_width("+" + eq_fill)

    text("+" + eq_fill, 16,      10, c_frame, 5)
    text("+",           right_x, 10, c_frame, 5)

    status = sprintf(
      "| AQUARIUM VIEW (%dx%d) | Temperament: %-7s | Mood: %s",
      world.width, world.height, learner.temperament.to_s.upcase, fish.status_note
    )
    text(status, 16,      28, c_text,  5)
    text("|",    right_x, 28, c_frame, 5)
  end

  def draw_tank_frame(world, now_sec, _cols)
    c_water   = Gosu::Color.argb(0xff_38a3a5)
    c_shimmer = Gosu::Color.argb(0x66_80ffdb)
    c_frame   = Gosu::Color.argb(0xff_57cc99)
    c_sand    = Gosu::Color.argb(0xff_d4a373)
    c_pebble  = Gosu::Color.argb(0xff_b08968)

    # Exact pixel width between the left wall (x = 16) and right margin
    target_inner_px = world.width - 48
    bottom_fill     = FitCharsToWidth("=", target_inner_px)
    right_x         = 16 + @font.text_width("+" + bottom_fill)

    # Animated water surface fitted to exact pixel width
    phase     = (now_sec * 3).to_i % 2
    wave_unit = phase.zero? ? "~^~_" : "_~^~"
    surface   = FitCharsToWidth(wave_unit, target_inner_px)
    shimmer   = FitCharsToWidth("  .  `   .   '  ", target_inner_px)

    text("|" + surface, 16, 52, c_water,   1)
    text("|" + shimmer, 16, 68, c_shimmer, 1)

    # Left and right glass walls locked to 16 and right_x
    top_y = 52
    bot_y = world.height - 64
    (top_y..bot_y).step(@cell_h.to_i) do |y|
      tick = ((y - top_y) / @cell_h.to_i) % 5 == 0 ? "+" : "|"
      text(tick, 16,      y, c_frame, 1)
      text(tick, right_x, y, c_frame, 1)
    end

    # Multi-layered substrate bed fitted to the exact same pixel width
    sand_top = FitCharsToWidth("._~.,.~_.",       target_inner_px)
    pebbles  = FitCharsToWidth("o.O.o..o.O.o..*", target_inner_px)

    text("|" + sand_top,   16,      bot_y + 4,  c_sand,   2)
    text("|",              right_x, bot_y + 4,  c_frame,  2)
    text("|" + pebbles,    16,      bot_y + 20, c_pebble, 2)
    text("|",              right_x, bot_y + 20, c_frame,  2)
    text("+" + bottom_fill, 16,     bot_y + 36, c_frame,  2)
    text("+",              right_x, bot_y + 36, c_frame,  2)
  end

  def draw_props(world, props, now_sec)
    c_leaf_bright = Gosu::Color.argb(0xff_52b788)
    c_leaf_deep   = Gosu::Color.argb(0xff_40916c)
    c_castle      = Gosu::Color.argb(0xff_ced4da)
    c_castle_base = Gosu::Color.argb(0xff_adb5bd)

    sand_y = world.height - 60

    props.each_with_index do |p, idx|
      if p.kind == :leaf
        sway = ((now_sec * 1.8 + idx).to_i % 2).zero?
        stalk = sway ? [
          "  (|)   ",
          "  ( | )  ",
          "    )|(   ",
          "  ( | )  ",
          "  )|(   ",
          "    |    ",
          "   /|\\   "
        ] : [
          "    )|(   ",
          "  ( | )  ",
          "  (|)   ",
          "  ( | )  ",
          "    (|)   ",
          "    |    ",
          "   /|\\   "
        ]
        color = idx.even? ? c_leaf_bright : c_leaf_deep
        grid_sprite(stalk, p.x, sand_y + 4, color, 2)
      else
        # Every line is strictly 20 characters wide and symmetric
        castle_top = [
          ' [][][] /""\ [][][] ',
          '  |::| /____\ |::|  ',
          '  |[]|_|::::|_|[]|  ',
          '  |::::::__::::::|  ',
          '  |:::::/  \:::::|  ',
          '  |:#:::|  |:::#:|  '
        ]
        castle_foundation = [
          ' #%*###&*##*&###*%# ',
          '##%%*####**####*%%##'
        ]
        # Draw stone towers + rocky base anchored right onto the sand line
        grid_sprite(castle_top,        p.x, sand_y - (2 * @cell_h) + 6, c_castle,      2)
        grid_sprite(castle_foundation, p.x, sand_y + 6,                 c_castle_base, 2)
      end
    end
  end

  def draw_habit_marker(learner)
    c_mem = Gosu::Color.argb(0x77_ffd166)
    marker = [
      " .---. ",
      " | F | ",
      " '---' "
    ]
    sprite(marker, learner.preferred_food_x, learner.preferred_food_y, c_mem, 1)
  end

  def draw_ripples(ripples)
    c_rip = Gosu::Color.argb(0xbb_80ffdb)
    ripples.each do |r|
      art =
        if r.age < 0.45
          [" ( * ) "]
        elsif r.age < 0.95
          ["  .-.  ", " (   ) ", "  '-'  "]
        else
          [" .---. ", "(     )", " '---' "]
        end
      sprite(art, r.x, r.y, c_rip, 2)
    end
  end

  def draw_foods(foods)
    c_food = Gosu::Color.argb(0xff_ff9f1c)
    foods.each { |f| sprite(["(@)"], f.x, f.y, c_food, 3) }
  end

  def draw_bubbles(bubbles)
    c_bub = Gosu::Color.argb(0xaa_90e0ef)
    bubbles.each { |b| sprite([b.glyph], b.x, b.y, c_bub, 2) }
  end

  def draw_fish(fish, mouse_x, mouse_y, cursor_speed)
    color =
      if fish.learner.friendship > 0.68
        Gosu::Color.argb(0xff_ff80df) # Bonded rose/magenta
      elsif fish.energy < 0.30
        Gosu::Color.argb(0xff_90a4ae) # Drowsy slate
      elsif fish.hunger > 0.70
        Gosu::Color.argb(0xff_ffaa33) # Hungry amber
      else
        Gosu::Color.argb(0xff_55ffff) # Healthy cyan
      end

    eye = fish.energy < 0.28 ? "-" : (fish.hunger > 0.75 ? "O" : "o")
    mood = fish.mood_glyph(mouse_x, mouse_y, cursor_speed)

    art =
      if fish.facing == :right
        tail = fish.anim_frame.zero? ? "|\\" : "/\\"
        [
          "     #{mood.ljust(3)}    ",
          "    _.-=-._  ",
          " #{tail}<(((($#{eye}> ",
          "    '-=-'    "
        ]
      else
        tail = fish.anim_frame.zero? ? "/|" : "/\\"
        [
          "    #{mood.ljust(3)}     ",
          "  _.-=-._    ",
          " <#{eye}$))))>#{tail} ",
          "    '-=-'    "
        ]
      end

    sprite(art, fish.x, fish.y, color, 4)
  end

  def draw_cursor(mouse_x, mouse_y, cursor_speed)
    calm  = cursor_speed < 135.0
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