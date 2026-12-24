Industrius Nature 0.1.0a.R3 dedicated server

This package runs the authoritative server. It does not need the game client window.

Windows
1. Allow inbound UDP 7777, or the port you choose, in Windows Firewall.
2. Start start_server.bat, or run:
   IndustriusNatureServer.exe --headless --server --port 7777 --persist-dir "%APPDATA%\IndustriusNature\persist"
3. The server listens on all network interfaces.
4. Stop with Ctrl+C so characters and the world save.

Remote players need this machine's LAN address, public address, or DNS name. A different internet connection also needs UDP port forwarding on the router. Do not forward other ports.

Development tokens are disabled on this packaged server. Players join with the client menu and a server-issued character credential.

Logs are written under the user data directory in industrius_nature/logs/server.log.
Do not distribute the persistence directory.
