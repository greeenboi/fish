# config/settings.rb
require "gosu"

module Settings
  # Dynamically query screen specs (with safe fallbacks before Window init)
  def self.detect_tank_dimensions
    sw = Gosu.screen_width
    sh = Gosu.screen_height
    sw = 1280 if sw <= 0
    sh = 800  if sh <= 0

    # Leave room on the side/corner for the Control Window
    width  = [(sw * 0.72).to_i, 920].max
    height = [(sh * 0.82).to_i, 620].max
    [width, height]
  end

  FONT_SIZE = 16

  # Local UDP IPC ports between TankWindow and ControlWindow
  TANK_CMD_PORT      = 45_678
  CONTROL_STATE_PORT = 45_679

  # Learning & Persistence
  MEMORY_FILE       = "fish_memory.json"
  LEARNING_ALPHA    = 0.22
  DISCOUNT_GAMMA    = 0.86
  EXPLORE_EPSILON   = 0.10
  FOOD_HABIT_WEIGHT = 0.20

  # Revised Biology & Bond Rates
  BASE_METABOLISM   = 0.008  # passive hunger rise per second
  ACTIVE_METABOLISM = 0.012  # extra hunger rise when swimming fast
  SWIM_FATIGUE_RATE = 0.022  # energy drain at max speed
  CAVE_REST_RATE    = 0.110  # energy recovery inside the cave
  LEAF_REST_RATE    = 0.045  # energy recovery near sea leaves
  DECISION_INTERVAL = 0.40
end