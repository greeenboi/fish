# lib/habit_learner.rb
require "json"
require_relative "../config/settings"

class HabitLearner
  ACTIONS = %i[forage seek_leaf seek_cave approach_cursor inspect_new patrol].freeze

  attr_accessor :friendship, :preferred_food_x, :preferred_food_y

  def initialize(memory_file = Settings::MEMORY_FILE)
    @memory_file      = memory_file
    @q                = Hash.new { |h, k| h[k] = Hash.new(0.0) }
    @friendship       = 0.25
    @preferred_food_x = 450.0
    @preferred_food_y = 160.0
    @alpha            = Settings::LEARNING_ALPHA
    @gamma            = Settings::DISCOUNT_GAMMA
    @epsilon          = Settings::EXPLORE_EPSILON
    load_memory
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
    @q[state][action] = current + @alpha * (reward + @gamma * max_next - current)
    @friendship = (@friendship + reward * 0.025).clamp(0.0, 1.0)
  end

  def save_memory
    File.write(@memory_file, JSON.pretty_generate({
      friendship:       @friendship,
      preferred_food_x: @preferred_food_x,
      preferred_food_y: @preferred_food_y,
      q:                @q
    }))
  end

  def reset_memory!
    @q.clear
    @friendship       = 0.25
    @preferred_food_x = 450.0
    @preferred_food_y = 160.0
    File.delete(@memory_file) if File.exist?(@memory_file)
  end

  private

  def load_memory
    return unless File.exist?(@memory_file)

    data = JSON.parse(File.read(@memory_file))
    @friendship       = data.fetch("friendship", 0.25).to_f
    @preferred_food_x = data.fetch("preferred_food_x", 450.0).to_f
    @preferred_food_y = data.fetch("preferred_food_y", 160.0).to_f
    (data["q"] || {}).each do |s_key, actions|
      actions.each { |a_key, val| @q[s_key][a_key.to_sym] = val.to_f }
    end
  rescue JSON::ParserError
    # Start fresh if memory file is corrupted
  end
end