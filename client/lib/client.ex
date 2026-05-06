defmodule MiniDiscord.Client do
  @doc """
  Point d'entrée principal du client.
  host : nom type 'xxxbore.pub'
  port : entier ex: 4040
  """
  def start(host, port) do
    case :gen_tcp.connect(host, port, [:binary, packet: :line, active: false]) do
      {:ok, socket} ->
        rencontre(socket)

        receiver = Task.async(fn -> receive_loop(socket) end)
        sender = Task.async(fn -> send_loop(socket) end)

        Task.await(receiver, :infinity)
        Task.await(sender, :infinity)

      {:error, reason} ->
        IO.puts("Erreur de connexion : #{inspect(reason)}")
    end
  end

  defp rencontre(socket) do
    # Lire bienvenue
    recv_print(socket)

    # Lire "Entre ton pseudo :"
    recv_print(socket)

    pseudo = IO.gets("")
    :gen_tcp.send(socket, ensure_crlf(pseudo))

    # Lire confirmation + commandes
    recv_print(socket)
    recv_print(socket)

    :ok
  end

  defp receive_loop(socket) do
    case :gen_tcp.recv(socket, 0) do
      {:ok, msg} ->
        IO.write(msg)
        receive_loop(socket)

      {:error, _reason} ->
        IO.puts("Déconnecté")
        :ok
    end
  end

  defp send_loop(socket) do
    case IO.gets("") do
      nil ->
        :gen_tcp.close(socket)

      msg ->
        :gen_tcp.send(socket, ensure_crlf(msg))

        if String.trim(msg) == "/quit" do
          :gen_tcp.close(socket)
        else
          send_loop(socket)
        end
    end
  end

  defp recv_print(socket) do
    case :gen_tcp.recv(socket, 0) do
      {:ok, msg} ->
        IO.write(msg)

      {:error, reason} ->
        IO.puts("Erreur réception : #{inspect(reason)}")
    end
  end

  defp ensure_crlf(nil), do: "\r\n"

  defp ensure_crlf(msg) do
    String.trim(msg) <> "\r\n"
  end
end