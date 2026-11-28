# lib/control_window.rb
require "gosu"
require_relative "../config/settings"
require_relative "ipc_bus"

class ControlWindow < Gosu::Window
  WIDTH  = 520
  HEIGHT = 540

  BUTTONS = [
    { id: "drop_food",    key: "[1]", label: "Drop 1 Food Pellet (at Habit Spot)", y_range: 345..378 },
    { id: "drop_pinch",   key: "[2]", label: "Drop Pinch of 3 Pellets",            y_range: 386..419 },
    { id: "tap_glass",    key: "[G]", label: "Gentle Glass Tap (Call Fish)",       y_range: 427..460 },
    { id: "toggle_habit", key: "[H]", label: "Toggle [F] Habit Zone Indicator",    y_range: 468..501 }
  ].freeze

  def initialize
    super(WIDTH, HEIGHT, false)
    self.caption = "Window 2 — Fish Controls & Telemetry"
    @font = Gosu::Font.new(15, name: Gosu.default_font_name)
    @ipc  = IpcNode.new(Settings::CONTROL_STATE_PORT, Settings::TANK_CMD_PORT)

    @telemetry = {
      temperament: "curious",
      hunger:      0.35,
      energy:      0.85,
      bond:        0.25,
      action:      "patrol",
      state:       "waking_up",
      note:        "Connecting to Tank Window...",
      food_count:  0,
      show_habit:  true,
      q_values:    {}
    }
    @flash_btn  = nil
    @flash_time = 0.0
  end

  def button_down(id)
    case id
    when Gosu::KB_1
      trigger_command("drop_food")
    when Gosu::KB_2
      trigger_command("drop_pinch")
    when Gosu::KB_G
      trigger_command("tap_glass")
    when Gosu::KB_H
      trigger_command("toggle_habit")
    when Gosu::MS_LEFT
      clicked = BUTTONS.find { |b| b[:y_range].cover?(mouse_y) && mouse_x.between?(20, WIDTH - 20) }
      trigger_command(clicked[:id]) if clicked
    when Gosu::KB_ESCAPE
      @ipc.send_msg({ cmd: "quit" })
      close
    end
  end

  def update
    @ipc.poll_messages.each do |msg|
      if msg[:cmd] == "shutdown"
        close
        return
      end
      @telemetry.merge!(msg)
    end
  end

  def draw
    c_green = Gosu::Color.argb(0xff_66ff99)
    c_white = Gosu::Color.argb(0xff_dceefb)
    c_amber = Gosu::Color.argb(0xff_ffd166)
    c_cyan  = Gosu::Color.argb(0xff_80ffdb)
    c_pink  = Gosu::Color.argb(0xff_ff80df)

    hr = "+" + ("-" * 58) + "+"

    # 1. Vitals & Temperament Panel
    line(hr, 16, 12, c_green)
    line("| FISH VITALS & TEMPERAMENT".ljust(59) + "|", 16, 30, c_cyan)
    line(hr, 16, 48, c_green)

    temp_str = @telemetry[:temperament].to_s.upcase
    line(sprintf("| Temperament : %-12s   Pellets in Tank : %-9d |", temp_str, @telemetry[:food_count].to_i), 16, 68, c_white)
    line(sprintf("| Hunger      : %-42s |", ascii_bar(@telemetry[:hunger].to_f, 20, invert_warn: true)),  16, 90, c_amber)
    line(sprintf("| Energy      : %-42s |", ascii_bar(@telemetry[:energy].to_f, 20)),                      16, 112, c_green)
    line(sprintf("| Bond/Trust  : %-42s |", ascii_bar(@telemetry[:bond].to_f,   20)),                      16, 134, c_pink)
    line(hr, 16, 154, c_green)

    # 2. Brain State & Q-Values Panel
    line("| LIVE BRAIN STATE & LEARNED Q-PREFERENCES".ljust(59) + "|", 16, 174, c_cyan)
    line(sprintf("| Active Mode : %-42s |", @telemetry[:action].to_s.upcase), 16, 194, c_amber)
    line(sprintf("| Thought     : %-42s |", @telemetry[:note].to_s[0, 42]),   16, 214, c_white)
    line(sprintf("| Sensor Key  : %-42s |", @telemetry[:state].to_s[0, 42]),  16, 234, c_white)
    line("|" + ("." * 58) + "|", 16, 252, c_green)

    q_hash = @telemetry[:q_values] || {}
    %i[forage seek_leaf seek_cave approach_cursor patrol].each_slice(2).with_index do |pair, idx|
      left_k, right_k = pair
      left_v  = q_hash[left_k]  || q_hash[left_k.to_s]  || 0.0
      right_v = right_k ? (q_hash[right_k] || q_hash[right_k.to_s] || 0.0) : nil

      l_txt = sprintf("%-15s: %+5.2f", left_k, left_v)
      r_txt = right_k ? sprintf("%-15s: %+5.2f", right_k, right_v) : ""
      line(sprintf("| %-26s  %-28s |", l_txt, r_txt), 16, 270 + idx * 18, c_white)
    end
    line(hr, 16, 324, c_green)

    # 3. Interactive ASCII Buttons
    now_sec = Gosu.milliseconds / 1000.0
    BUTTONS.each do |btn|
      hovered = btn[:y_range].cover?(mouse_y) && mouse_x.between?(20, WIDTH - 20)
      flashed = (@flash_btn == btn[:id]) && (now_sec - @flash_time < 0.18)
      color   = flashed ? c_pink : (hovered ? c_amber : c_cyan)
      border  = hovered ? "+" + ("=" * 58) + "+" : "+" + ("-" * 58) + "+"
      y_top   = btn[:y_range].begin

      line(border, 16, y_top, color)
      line(sprintf("| %-4s %-51s |", btn[:key], btn[:label]), 16, y_top + 14, color)
      line(border, 16, y_top + 28, color)
    end

    line("Tip: Click inside Window 1 to drop food at any exact spot.", 20, 512, c_white)
  end

  private

  def trigger_command(cmd_id)
    @ipc.send_msg({ cmd: cmd_id })
    @flash_btn  = cmd_id
    @flash_time = Gosu.milliseconds / 1000.0
  end

  def line(str, x, y, color)
    @font.draw_text(str, x, y, 1, 1.0, 1.0, color)
  end

  def ascii_bar(val, slots = 20, invert_warn: false)
    v = val.clamp(0.0, 1.0)
    filled = (v * slots).round
    empty  = slots - filled
    tag =
      if invert_warn
        v > 0.70 ? "STARVING" : (v > 0.38 ? "PECKISH" : "FULL")
      else
        "#{((v * 100).round)}%"
      end
    "[#{'#' * filled}#{'.' * empty}] #{tag}"
  end
end