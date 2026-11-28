# lib/ipc_bus.rb
require "socket"
require "json"

class IpcNode
  def initialize(bind_port, target_port)
    @target_port = target_port
    @socket = UDPSocket.new
    @socket.bind("127.0.0.1", bind_port)
  rescue Errno::EADDRINUSE
    # Fallback to ephemeral port if already bound
    @socket = UDPSocket.new
    @socket.bind("127.0.0.1", 0)
  end

  def send_msg(payload)
    data = JSON.generate(payload)
    @socket.send(data, 0, "127.0.0.1", @target_port)
  rescue StandardError
    nil
  end

  def poll_messages
    messages = []
    loop do
      raw, _ = @socket.recvfrom_nonblock(4096)
      messages << JSON.parse(raw, symbolize_names: true)
    end
    messages
  rescue IO::WaitReadable, JSON::ParserError
    messages
  end

  def close
    @socket.close unless @socket.closed?
  end
end