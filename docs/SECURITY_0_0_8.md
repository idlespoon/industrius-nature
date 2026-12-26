# Security notes for build 0.1.0a.1

These notes began with build 0.0.8 and still apply to the current local playtest build, 0.1.1b.R4, protocol 16. The file name is unchanged so existing links keep working.

The dedicated server remains authoritative for movement, inventory, combat, harvesting, crafting, production, construction, currency, and persistence. Client RPCs are checked for server context and, where the action belongs to a player, for the sending peer. The PRE-0.1.0a animation prototype does not change that authority.

## Playtest identity

External players do not receive the development tokens. The client menu asks for a username and an optional 4-digit number. The server reserves that exact username and number, shown as `idlespoon #7447`, and issues a random credential on the first successful join. The server stores a hash of that credential. The client stores the credential in `user://`. A username is not authentication. The reserved number stays with that character.

This is an interim playtest system. It is not production authentication. Anyone who copies the local credential file can resume that character while it is offline. Duplicate login is rejected while the character is already connected. A wrong credential cannot load the character.

Packaged servers reject the development spawn path unless started with `--allow-dev-auth`. That flag is for local automated tests and source-tree development. Do not enable it on a server reachable by the internet.

A playtest server has an admin console (`~`). Every line typed there is checked, run and logged on the server, and only for players who proved that they know the admin password. The password is chosen on the computer that hosts. Only a salted hash is kept, in `admin_password.cfg` in the game's user folder there, and the password never travels over the network. After five wrong tries an address has to wait, longer each time. Test tools without the console, such as F10 and the class test calls, work for players on the hosting computer and for admins. Start the server with `--no-dev-cheats` to switch all of it off. Do not leave test tools on for a server reachable by the internet.

## Version check

The client sends a protocol number during join. Build 0.1.1b.R4 uses protocol 16. A mismatch is rejected and logged with the protocol numbers only.

## Limits

Join attempts from one connection are spaced by a short cooldown. Movement input faster than the server accepts is ignored. Production jobs ignore a repeated request id.

## Not included

There is no account password, no encrypted credential store, no automatic update channel, and no DDoS protection. Keep the external test server limited to invited participants. Do not publish persistence files, credentials, or server logs that might contain player names.

Credentials are not written to the server console by the join path.
