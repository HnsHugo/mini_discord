defmodule MiniDiscord.ChatServer do
  use GenServer
  require Logger

  def start_link(port) do
    GenServer.start_link(__MODULE__, port, name: __MODULE__)
  end

  def init(port) do
    {:ok, listen_socket} =
      :gen_tcp.listen(port, [
        :binary,
        packet: 4,
        active: false,
        reuseaddr: true
      ])

    Logger.info("Serveur démarré sur le port #{port}")
    send(self(), :accept)

    {:ok, %{listen_socket: listen_socket}}
  end

  def handle_info(:accept, state) do
    {:ok, socket} = :gen_tcp.accept(state.listen_socket)

    Task.Supervisor.start_child(MiniDiscord.TaskSupervisor, fn ->
      MiniDiscord.ClientHandler.start(socket)
    end)

    send(self(), :accept)
    {:noreply, state}
  end
end