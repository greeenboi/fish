# main.rb
require "rbconfig"

if defined?(Ocran)
  # Load both windows so OCRAN can detect their dependencies without opening
  # the GUI or spawning the companion process during its dependency scan.
  require_relative "lib/tank_window"
  require_relative "lib/control_window"
elsif ARGV.include?("--controls")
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
