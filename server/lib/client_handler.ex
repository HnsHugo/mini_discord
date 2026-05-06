defmodule MiniDiscord.ClientHandler do
  require Logger

  def start(socket) do
    :gen_tcp.send(socket, "Bienvenue sur MiniDiscord!\r\n")

    pseudo = choisir_pseudo(socket)

    salon = "general"
    rejoindre_ou_creer_salon(salon, self())

    :gen_tcp.send(socket, "Connecté au salon #{salon}\r\n")
    :gen_tcp.send(socket, "Commandes : /list, /join <salon>, /join <salon> <mdp>, /quit\r\n")

    loop(socket, pseudo, salon)
  end

  defp choisir_pseudo(socket) do
    :gen_tcp.send(socket, "Entre ton pseudo :\r\n")

    case :gen_tcp.recv(socket, 0) do
      {:ok, pseudo} ->
        pseudo = String.trim(pseudo)

        cond do
          pseudo == "" ->
            :gen_tcp.send(socket, "Pseudo vide interdit.\r\n")
            choisir_pseudo(socket)

          pseudo_disponible?(pseudo) ->
            reserver_pseudo(pseudo)
            pseudo

          true ->
            :gen_tcp.send(socket, "Pseudo déjà pris.\r\n")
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
        :gen_tcp.send(socket, msg <> "\r\n")
        loop(socket, pseudo, salon)
    after
      100 ->
        case :gen_tcp.recv(socket, 0, 100) do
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

        :gen_tcp.send(socket, "Salons actifs : #{salons}\r\n")
        loop(socket, pseudo, salon)

      String.starts_with?(commande, "/join ") ->
        args =
          commande
          |> String.replace_prefix("/join ", "")
          |> String.trim()
          |> String.split(" ", parts: 2)

        nouveau_salon = Enum.at(args, 0)
        password = Enum.at(args, 1)

        if nouveau_salon == nil or nouveau_salon == "" do
          :gen_tcp.send(socket, "Usage : /join nom_salon ou /join nom_salon motdepasse\r\n")
          loop(socket, pseudo, salon)
        else
          case rejoindre_ou_creer_salon(nouveau_salon, self(), password) do
            :ok ->
              MiniDiscord.Salon.quitter(salon, self())
              :gen_tcp.send(socket, "Tu as rejoint le salon #{nouveau_salon}\r\n")
              loop(socket, pseudo, nouveau_salon)

            {:error, :bad_password} ->
              :gen_tcp.send(socket, "Mot de passe incorrect.\r\n")
              loop(socket, pseudo, salon)
          end
        end

      commande == "/quit" ->
        :gen_tcp.send(socket, "Déconnexion...\r\n")
        MiniDiscord.Salon.quitter(salon, self())
        liberer_pseudo(pseudo)
        :gen_tcp.close(socket)

      true ->
        :gen_tcp.send(socket, "Commande inconnue.\r\n")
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
end