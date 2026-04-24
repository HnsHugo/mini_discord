defmodule MiniDiscord.Salon do
  use GenServer

  def start_link(name) do
    GenServer.start_link(
      __MODULE__,
      %{name: name, clients: [], historique: []},
      name: via(name)
    )
  end

  def rejoindre(salon, pid), do: GenServer.call(via(salon), {:rejoindre, pid})
  def quitter(salon, pid), do: GenServer.call(via(salon), {:quitter, pid})
  def broadcast(salon, msg), do: GenServer.cast(via(salon), {:broadcast, msg})

  def lister do
    Registry.select(MiniDiscord.Registry, [
      {{:"$1", :_, :_}, [], [:"$1"]}
    ])
  end

  def init(state), do: {:ok, state}

  def handle_call({:rejoindre, pid}, _from, state) do
    Process.monitor(pid)

    Enum.each(state.historique, fn msg ->
      send(pid, {:message, msg})
    end)

    nouvel_etat = %{
      state |
      clients: [pid | state.clients]
    }

    {:reply, :ok, nouvel_etat}
  end

  def handle_call({:quitter, pid}, _from, state) do
    nouvel_etat = %{
      state |
      clients: List.delete(state.clients, pid)
    }

    {:reply, :ok, nouvel_etat}
  end

  def handle_cast({:broadcast, msg}, state) do
    Enum.each(state.clients, fn pid ->
      send(pid, {:message, msg})
    end)

    nouvel_historique =
      [msg | state.historique]
      |> Enum.take(10)

    nouvel_etat = %{
      state |
      historique: nouvel_historique
    }

    {:noreply, nouvel_etat}
  end

  def handle_info({:DOWN, _ref, :process, pid, _reason}, state) do
    nouvel_etat = %{
      state |
      clients: List.delete(state.clients, pid)
    }

    {:noreply, nouvel_etat}
  end

  defp via(name), do: {:via, Registry, {MiniDiscord.Registry, name}}
end