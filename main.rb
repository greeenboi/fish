# main.rb
require "rbconfig"

if ARGV.include?("--controls")
  require_relative "lib/control_window"
  ControlWindow.new.show
else
  require_relative "lib/tank_window"

  # Launch Window 2 (Control Deck) in a companion Ruby process
  control_pid = Process.spawn(RbConfig.ruby, __FILE__, "--controls")

  begin
    TankWindow.new.show
  ensure
    # Ensure Window 2 closes cleanly when Window 1 exits
    begin
      Process.kill("TERM", control_pid)
    rescue Errno::ESRCH
      # Already closed
    end
  end
end