# mini_discord

# Q1. 
On utilise Process.monitor/1 pour surveiller le processus client. Si ce client se termine ou se déconnecte, le salon reçoit automatiquement un message {:DOWN, ...} et peut le retirer de la liste des clients.

# Q2.
Si handle_info({:DOWN, ...}) n’est pas implémenté, les pids morts restent dans state.clients. Le salon garde donc des clients déconnectés, ce qui rend peut provoquer des envois inutiles vers des processus qui n’existent plus.

# Q3. 
handle_call est synchrone, l’appelant attend une réponse
handle_cast est asynchrone, l’appelant envoie une requête sans attendre de retour. 
Le broadcast est un cast car envoyer un message à tous les clients ne nécessite pas de réponse immédiate.

# Q4.
Oui, le salon redémarre après le kill.
Il est lancé sous un DynamicSupervisor, donc quand on tue le processus avec Process.exit, le superviseur détecte sa mort et le relance automatiquement.
Par contre, son état est perdu (liste des clients vide), car il redémarre avec l’état initial.

# Q5.
:one_for_one -> seul le processus qui crash est redémarré
:one_for_all -> tous les processus enfants sont redémarrés si un seul crash

Ici on utilise :one_for_one pour que chaque salon soit indépendant.

