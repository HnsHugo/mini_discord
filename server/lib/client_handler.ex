defmodule MiniDiscord.ClientHandler do
  require Logger

  @cle :crypto.hash(:sha256, "mini_discord_secret")

  def start(socket) do
    send_msg(socket, "Bienvenue sur MiniDiscord!\r\n")
    send_msg(socket, "Entre ton pseudo :\r\n")

    pseudo = choisir_pseudo(socket)

    salon = "general"
    rejoindre_ou_creer_salon(salon, self())

    send_msg(socket, "Connecté au salon #{salon}\r\n")
    send_msg(socket, "Commandes : /list, /join <salon>, /join <salon> <mdp>, /quit\r\n")

    loop(socket, pseudo, salon)
  end

  defp choisir_pseudo(socket) do
    case recv_msg(socket) do
      {:ok, pseudo} ->
        pseudo = String.trim(pseudo)

        cond do
          pseudo == "" ->
            send_msg(socket, "Pseudo vide interdit.\r\n")
            choisir_pseudo(socket)

          pseudo_disponible?(pseudo) ->
            reserver_pseudo(pseudo)
            pseudo

          true ->
            send_msg(socket, "Pseudo déjà pris.\r\n")
            send_msg(socket, "Entre ton pseudo :\r\n")
            choisir_pseudo(socket)
        end

      {:error, _reason} ->
        :gen_tcp.close(socket)
        exit(:client_deconnecte)
    end
  end

  defp loop(socket, pseudo, salon) do
    receive do
      {:message, msg} ->
        send_msg(socket, msg <> "\r\n")
        loop(socket, pseudo, salon)
    after
      100 ->
        case recv_msg(socket, 100) do
          {:ok, msg} ->
            msg = String.trim(msg)

            cond do
              msg == "" ->
                loop(socket, pseudo, salon)

              String.starts_with?(msg, "/") ->
                gerer_commande(socket, pseudo, salon, msg)

              true ->
                MiniDiscord.Salon.broadcast(salon, "#{pseudo}: #{msg}")
                loop(socket, pseudo, salon)
            end

          {:error, :timeout} ->
            loop(socket, pseudo, salon)

          {:error, reason} ->
            Logger.info("Client déconnecté : #{inspect(reason)}")
            MiniDiscord.Salon.quitter(salon, self())
            liberer_pseudo(pseudo)
            :gen_tcp.close(socket)
        end
    end
  end

  defp gerer_commande(socket, pseudo, salon, commande) do
    cond do
      commande == "/list" ->
        salons =
          MiniDiscord.Salon.lister()
          |> Enum.join(", ")

        send_msg(socket, "Salons actifs : #{salons}\r\n")
        loop(socket, pseudo, salon)

      String.starts_with?(commande, "/join ") ->
        args =
          commande
          |> String.replace_prefix("/join ", "")
          |> String.trim()
          |> String.split(" ", parts: 2)

        nouveau_salon = Enum.at(args, 0)
        password = Enum.at(args, 1)

        case rejoindre_ou_creer_salon(nouveau_salon, self(), password) do
          :ok ->
            MiniDiscord.Salon.quitter(salon, self())
            send_msg(socket, "Tu as rejoint le salon #{nouveau_salon}\r\n")
            loop(socket, pseudo, nouveau_salon)

          {:error, :bad_password} ->
            send_msg(socket, "Mot de passe incorrect.\r\n")
            loop(socket, pseudo, salon)
        end

      commande == "/quit" ->
        send_msg(socket, "Déconnexion...\r\n")
        MiniDiscord.Salon.quitter(salon, self())
        liberer_pseudo(pseudo)
        :gen_tcp.close(socket)

      true ->
        send_msg(socket, "Commande inconnue.\r\n")
        loop(socket, pseudo, salon)
    end
  end

  defp rejoindre_ou_creer_salon(salon, pid, password \\ nil) do
    case DynamicSupervisor.start_child(
           MiniDiscord.SalonSupervisor,
           {MiniDiscord.Salon, salon}
         ) do
      {:ok, _pid} -> :ok
      {:error, {:already_started, _pid}} -> :ok
      {:error, {:already_present, _pid}} -> :ok
      {:error, _reason} -> :ok
    end

    MiniDiscord.Salon.rejoindre(salon, pid, password)
  end

  defp pseudo_disponible?(pseudo) do
    :ets.lookup(:pseudos, pseudo) == []
  end

  defp reserver_pseudo(pseudo) do
    :ets.insert(:pseudos, {pseudo, self()})
  end

  defp liberer_pseudo(pseudo) do
    :ets.delete(:pseudos, pseudo)
  end

  defp send_msg(socket, msg) do
    :gen_tcp.send(socket, chiffrer(msg))
  end

  defp recv_msg(socket, timeout \\ :infinity) do
    case :gen_tcp.recv(socket, 0, timeout) do
      {:ok, data} -> {:ok, dechiffrer(data)}
      error -> error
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
end