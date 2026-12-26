# Hosting Industrius Nature 0.1.0c.R3

The dedicated server is authoritative. Clients send input and requests. The server decides movement, inventory, combat, harvesting, crafting, production, construction, currency, and saves. The current local playtest build is 0.1.1b.R4, protocol 16. Players reserve a username with exact spelling and a 4-digit number, shown as `idlespoon #7447`. Leave the number blank to reserve a free number. Client and server builds must use that same protocol.

This playtest identity is interim. A display name is not authentication. The server issues a random character credential, stores only a hash, and the client keeps the credential in `user://`. Do not share credentials. Development tokens `dev-alpha` and `dev-bravo` are for local automated tests only and are not part of the release packages.

## Self-hosted Windows server

1. Allow inbound UDP port 7777 in Windows Firewall. Do not open unrelated ports.
2. Start the server:

```powershell
.\IndustriusNatureServer.exe --server --port 7777 --persist-dir "$env:APPDATA\IndustriusNature\persist"
```

From the source tree during development:

```powershell
& $godot --headless --path $project -- --server --port 7777 --persist-dir "$project\tests\results\persist_play"
```

3. The server listens on all interfaces. Local clients can use the LAN address. Remote clients need the public address or DNS name.
4. For a different network, forward UDP 7777 on the router to the server machine. Do not change router settings unless you intend to host.
5. Stop the server with Ctrl+C or by closing the console. Shutdown saves characters and the world.
6. This playtest server has an admin console for testing (`~`, see `ADMIN_CONSOLE.md`). Nobody can use it before you choose an admin password on this computer, and players elsewhere need that password. Start with `--no-dev-cheats` to switch all test tools off, or with `--cheats-here-only` to keep them on this computer.

## Linux virtual machine

Export the Linux dedicated server, copy the server binary to the machine, and run:

```bash
./IndustriusNatureServer.x86_64 --headless --server --port 7777 --persist-dir /var/lib/industrius-nature/persist
```

Keep the persistence directory private and backed up. Server logs go to the user data directory when the process is not running from the source tree. Restart by stopping the process and starting the same command. No cloud purchase or deployment is part of this build.

## Troubleshooting

- Connection timed out: confirm the server printed `Server listening`, the port matches, and UDP 7777 is allowed.
- Version rejected: client and server builds must use the same protocol. Build 0.1.1b.R4 uses protocol 16.
- Character already connected: disconnect the other session first.
- Saved credential rejected: use New character only if you intend to abandon the old save.
