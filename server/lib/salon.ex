defmodule MiniDiscord.Salon do
  use GenServer

  def start_link(name) do
    GenServer.start_link(
      __MODULE__,
      %{name: name, clients: [], historique: [], password: nil},
      name: via(name)
    )
  end

  def rejoindre(salon, pid, password \\ nil) do
    GenServer.call(via(salon), {:rejoindre, pid, password})
  end

  def quitter(salon, pid), do: GenServer.call(via(salon), {:quitter, pid})
  def broadcast(salon, msg), do: GenServer.cast(via(salon), {:broadcast, msg})

  def definir_password(salon, password) do
    GenServer.call(via(salon), {:password, password})
  end

  def lister do
    Registry.select(MiniDiscord.Registry, [
      {{:"$1", :_, :_}, [], [:"$1"]}
    ])
  end

  def init(state), do: {:ok, state}

  def handle_call({:rejoindre, pid, password}, _from, state) do
    cond do
      state.password != nil and hash(password || "") != state.password ->
        {:reply, {:error, :bad_password}, state}

      true ->
        Process.monitor(pid)

        Enum.each(Enum.reverse(state.historique), fn msg ->
          send(pid, {:message, msg})
        end)

        new_state = %{
          state |
          clients: Enum.uniq([pid | state.clients])
        }

        {:reply, :ok, new_state}
    end
  end

  def handle_call({:quitter, pid}, _from, state) do
    new_state = %{
      state |
      clients: List.delete(state.clients, pid)
    }

    {:reply, :ok, new_state}
  end

  def handle_call({:password, password}, _from, state) do
    {:reply, :ok, %{state | password: hash(password)}}
  end

  def handle_cast({:broadcast, msg}, state) do
    Enum.each(state.clients, fn pid ->
      send(pid, {:message, msg})
    end)

    new_historique =
      [msg | state.historique]
      |> Enum.take(10)

    {:noreply, %{state | historique: new_historique}}
  end

  def handle_info({:DOWN, _ref, :process, pid, _reason}, state) do
    new_state = %{
      state |
      clients: List.delete(state.clients, pid)
    }

    {:noreply, new_state}
  end

  defp hash(password) do
    :crypto.hash(:sha256, password)
  end

  defp via(name), do: {:via, Registry, {MiniDiscord.Registry, name}}
end