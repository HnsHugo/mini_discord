defmodule MiniDiscord.Client do
  @max_len 500
  @cle :crypto.hash(:sha256, "mini_discord_secret")

  def start(host, port) do
    connect_with_retry(host, port, 1)
  end

  defp connect_with_retry(host, port, attempt) do
    case :gen_tcp.connect(host, port, [:binary, packet: 4, active: false]) do
      {:ok, socket} ->
        IO.puts("Connecté au serveur.")

        rencontre(socket)

        receiver = Task.async(fn -> receive_loop(socket, host, port) end)
        sender = Task.async(fn -> send_loop(socket) end)

        Task.await(receiver, :infinity)
        Task.await(sender, :infinity)

      {:error, reason} ->
        IO.puts("Tentative #{attempt} échouée : #{inspect(reason)}")
        :timer.sleep(2000)
        connect_with_retry(host, port, attempt + 1)
    end
  end

  defp rencontre(socket) do
    recv_print(socket)
    recv_print(socket)

    pseudo = IO.gets("")
    send_msg(socket, pseudo)

    recv_print(socket)
    recv_print(socket)

    :ok
  end

  defp receive_loop(socket, host, port) do
    case recv_msg(socket) do
      {:ok, msg} ->
        msg_trim = String.trim(msg)

        case valider_message(msg_trim) do
          {:ok, _} -> IO.write(msg)
          {:error, reason} -> IO.puts("Message reçu ignoré : #{reason}")
        end

        receive_loop(socket, host, port)

      {:error, reason} ->
        IO.puts("\nConnexion perdue : #{inspect(reason)}. Reconnexion...")
        :gen_tcp.close(socket)
        connect_with_retry(host, port, 1)
    end
  end

  defp send_loop(socket) do
    case IO.gets("") do
      nil ->
        :gen_tcp.close(socket)

      msg ->
        msg = String.trim(msg)

        case valider_message(msg) do
          {:ok, valid_msg} ->
            send_msg(socket, valid_msg)

            if valid_msg == "/quit" do
              :gen_tcp.close(socket)
            else
              send_loop(socket)
            end

          {:error, reason} ->
            IO.puts("Erreur : #{reason}")
            send_loop(socket)
        end
    end
  end

  defp recv_print(socket) do
    case recv_msg(socket) do
      {:ok, msg} -> IO.write(msg)
      {:error, reason} -> IO.puts("Erreur réception : #{inspect(reason)}")
    end
  end

  defp send_msg(socket, msg) do
    :gen_tcp.send(socket, chiffrer(ensure_crlf(msg)))
  end

  defp recv_msg(socket) do
    case :gen_tcp.recv(socket, 0) do
      {:ok, data} -> {:ok, dechiffrer(data)}
      error -> error
    end
  end

  defp valider_message(msg) do
    cond do
      msg == "" ->
        {:error, "Message vide"}

      String.length(msg) > @max_len ->
        {:error, "Message trop long (max 500 chars)"}

      String.contains?(msg, ["\\", "?", "<", ">", "{", "}", "[", "]"]) ->
        {:error, "Message contient des caractères interdits"}

      true ->
        {:ok, msg}
    end
  end

  defp chiffrer(msg) do
    iv = :crypto.strong_rand_bytes(16)
    chiffre = :crypto.crypto_one_time(:aes_256_ctr, @cle, iv, msg, true)
    iv <> chiffre
  end

  defp dechiffrer(data) do
    <<iv::binary-size(16), chiffre::binary>> = data
    :crypto.crypto_one_time(:aes_256_ctr, @cle, iv, chiffre, false)
  end

  defp ensure_crlf(nil), do: "\r\n"
  defp ensure_crlf(msg), do: String.trim(msg) <> "\r\n"
end