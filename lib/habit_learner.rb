# lib/habit_learner.rb
require "json"
require_relative "../config/settings"

class HabitLearner
  ACTIONS = %i[forage seek_leaf seek_cave approach_cursor patrol].freeze

  TEMPERAMENTS = {
    timid:   { bond_Range: 0.08..0.18, hunger_range: 0.25..0.45, energy_range: 0.65..0.85, trust_gain: 0.85, startle_penalty: 1.35 },
    curious: { bond_Range: 0.20..0.34, hunger_range: 0.30..0.50, energy_range: 0.75..0.95, trust_gain: 1.20, startle_penalty: 0.90 },
    glutton: { bond_Range: 0.15..0.28, hunger_range: 0.45..0.68, energy_range: 0.60..0.80, trust_gain: 1.15, startle_penalty: 1.00 },
    chill:   { bond_Range: 0.18..0.30, hunger_range: 0.20..0.38, energy_range: 0.80..0.96, trust_gain: 1.00, startle_penalty: 0.70 }
  }.freeze

  attr_accessor :friendship, :preferred_food_x, :preferred_food_y
  attr_reader   :temperament, :initial_hunger, :initial_energy

  def initialize(default_x, default_y, memory_file = Settings::MEMORY_FILE)
    @memory_file = memory_file
    @q           = Hash.new { |h, k| h[k] = Hash.new(0.0) }
    @alpha       = Settings::LEARNING_ALPHA
    @gamma       = Settings::DISCOUNT_GAMMA
    @epsilon     = Settings::EXPLORE_EPSILON

    seed_random_starting_point(default_x, default_y)
    load_memory
  end

  def temperament_profile
    TEMPERAMENTS[@temperament] || TEMPERAMENTS[:curious]
  end

  def record_food_drop(x, y)
    w = Settings::FOOD_HABIT_WEIGHT
    @preferred_food_x = (@preferred_food_x * (1.0 - w)) + (x * w)
    @preferred_food_y = (@preferred_food_y * (1.0 - w)) + (y * w)
  end

  def choose_action(state)
    return ACTIONS.sample if rand < @epsilon

    values = ACTIONS.map { |a| [a, @q[state][a]] }
    best_score = values.map(&:last).max
    best_actions = values.select { |_, score| score == best_score }.map(&:first)
    best_actions.sample
  end

  def learn(state, action, reward, next_state)
    current  = @q[state][action]
    max_next = ACTIONS.map { |a| @q[next_state][a] }.max
    @q[state][action] = (current + @alpha * (reward + @gamma * max_next - current)).clamp(-5.0, 5.0)
  end

  # Dedicated bond adjustment with diminishing returns at high trust and sharper loss on startle
  def adjust_bond(delta)
    profile = temperament_profile
    scaled =
      if delta >= 0
        # Harder to gain the last 20% of bond; scaled by temperament
        headroom = 1.0 - (@friendship * 0.55)
        delta * profile[:trust_gain] * headroom
      else
        delta * profile[:startle_penalty]
      end
    @friendship = (@friendship + scaled).clamp(0.0, 1.0)
  end

  def q_snapshot_for(state)
    ACTIONS.each_with_object({}) do |act, hash|
      hash[act] = @q[state][act].round(2)
    end
  end

  def save_memory(fish_hunger = nil, fish_energy = nil)
    File.write(@memory_file, JSON.pretty_generate({
      temperament:      @temperament,
      friendship:       @friendship.round(4),
      last_hunger:      (fish_hunger || @initial_hunger).round(4),
      last_energy:      (fish_energy || @initial_energy).round(4),
      preferred_food_x: @preferred_food_x.round(1),
      preferred_food_y: @preferred_food_y.round(1),
      q:                @q
    }))
  end

  private

  def seed_random_starting_point(default_x, default_y)
    @temperament      = TEMPERAMENTS.keys.sample
    profile           = temperament_profile
    @friendship       = rand(profile[:bond_Range])
    @initial_hunger   = rand(profile[:hunger_range])
    @initial_energy   = rand(profile[:energy_range])
    @preferred_food_x = default_x * rand(0.35..0.65)
    @preferred_food_y = default_y * rand(0.22..0.38)
  end

  def load_memory
    return unless File.exist?(@memory_file)

    data = JSON.parse(File.read(@memory_file))
    loaded_temp = data.fetch("temperament", @temperament.to_s).to_sym
    @temperament = TEMPERAMENTS.key?(loaded_temp) ? loaded_temp : :curious

    @friendship       = data.fetch("friendship", @friendship).to_f.clamp(0.0, 1.0)
    # Apply slight time-away drift so each run feels alive
    @initial_hunger   = (data.fetch("last_hunger", @initial_hunger).to_f + rand(0.05..0.15)).clamp(0.15, 0.80)
    @initial_energy   = (data.fetch("last_energy", @initial_energy).to_f + rand(0.05..0.18)).clamp(0.35, 0.98)
    @preferred_food_x = data.fetch("preferred_food_x", @preferred_food_x).to_f
    @preferred_food_y = data.fetch("preferred_food_y", @preferred_food_y).to_f

    (data["q"] || {}).each do |s_key, actions|
      actions.each { |a_key, val| @q[s_key][a_key.to_sym] = val.to_f }
    end
  rescue JSON::ParserError
    # Keep fresh random seed if file is unreadable
  end
end