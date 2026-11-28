# config/settings.rb
module Settings
  WINDOW_WIDTH  = 900
  WINDOW_HEIGHT = 600
  FONT_SIZE     = 16

  TANK_BOUNDS = {
    left:   65.0,
    right:  WINDOW_WIDTH - 65.0,
    top:    145.0,
    bottom: WINDOW_HEIGHT - 85.0
  }.freeze

  # Learning hyperparameters
  MEMORY_FILE       = "fish_memory.json"
  LEARNING_ALPHA    = 0.25
  DISCOUNT_GAMMA    = 0.85
  EXPLORE_EPSILON   = 0.12
  FOOD_HABIT_WEIGHT = 0.20

  # Fish biology & perception
  HUNGER_RATE       = 0.014
  CURIOSITY_RATE    = 0.010
  DECISION_INTERVAL = 0.40
  NOVELTY_WINDOW    = 12.0 # seconds a newly placed prop counts as "new"
end