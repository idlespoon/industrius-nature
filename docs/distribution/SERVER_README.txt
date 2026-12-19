Industrius Nature 0.0.9a dedicated server

This package runs the authoritative server. It does not need the game client window.

Windows
1. Allow inbound UDP 7777, or the port you choose, in Windows Firewall.
2. Start:
   IndustriusNatureServer.exe --server --port 7777 --persist-dir "%APPDATA%\IndustriusNature\persist"
3. The server listens on all network interfaces.
4. Stop with Ctrl+C so characters and the world save.

Linux
1. Allow UDP 7777 on the machine firewall.
2. chmod +x IndustriusNatureServer.x86_64
3. ./IndustriusNatureServer.x86_64 --headless --server --port 7777 --persist-dir /var/lib/industrius-nature/persist
4. Keep the persistence directory private. Back it up while the server is stopped.
5. Restart with the same command after a clean stop.

Remote players need this machine's LAN address, public address, or DNS name. A different internet connection also needs UDP port forwarding on the router. Do not forward other ports.

Development tokens are disabled on this packaged server. Players join with the client menu and a server-issued character credential.

Logs are written under the user data directory in industrius_nature/logs/server.log.
Do not distribute the persistence directory.
