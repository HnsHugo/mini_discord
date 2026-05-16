# mini_discord

# Q1.1. 
On utilise Process.monitor/1 pour surveiller le processus client. Si ce client se termine ou se déconnecte, le salon reçoit automatiquement un message {:DOWN, ...} et peut le retirer de la liste des clients.

# Q1.2.
Si handle_info({:DOWN, ...}) n’est pas implémenté, les pids morts restent dans state.clients. Le salon garde donc des clients déconnectés, ce qui rend peut provoquer des envois inutiles vers des processus qui n’existent plus.

# Q1.3. 
handle_call est synchrone, l’appelant attend une réponse
handle_cast est asynchrone, l’appelant envoie une requête sans attendre de retour. 
Le broadcast est un cast car envoyer un message à tous les clients ne nécessite pas de réponse immédiate.

# Q1.4.
Oui, le salon redémarre après le kill.
Il est lancé sous un DynamicSupervisor, donc quand on tue le processus avec Process.exit, le superviseur détecte sa mort et le relance automatiquement.
Par contre, son état est perdu (liste des clients vide), car il redémarre avec l’état initial.

# Q1.5.
:one_for_one -> seul le processus qui crash est redémarré
:one_for_all -> tous les processus enfants sont redémarrés si un seul crash

Ici on utilise :one_for_one pour que chaque salon soit indépendant.

# Q2.3.
OTP apporte une robustesse plus propre que notre code manuel. Avec un superviseur, les processus en échec sont surveillés et redémarrés automatiquement. Cela évite de devoir gérer soi-même tous les cas de crash. Dans notre code client, la reconnexion est faite manuellement avec une boucle, alors qu’OTP permet de structurer cette logique avec des superviseurs, des stratégies de redémarrage et une meilleure isolation des erreurs.

# Q2.4.

Pour éviter l’envoi de messages problématiques, une fonction valider_message/1 a été ajoutée côté client. Elle vérifie qu’un message n’est pas vide, ne dépasse pas 500 caractères et ne contient pas certains caractères interdits comme \, ?, < ou >. Cette fonction est appelée avant l’envoi d’un message, mais aussi lors de la réception afin d’ignorer les messages non conformes.

# Q2.5.

Les échanges TCP ne sont plus lisibles avec telnet car les messages sont désormais chiffrés avec AES-256-CTR. Le client et le serveur utilisent une clé partagée et un IV aléatoire pour chaque message. Les données circulant sur le réseau sont binaires et non lisibles directement.