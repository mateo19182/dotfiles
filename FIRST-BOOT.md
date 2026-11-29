# First boot on the new ZBook (instructions for a coding agent)

NixOS was just installed from this repo (`~/dotfiles`). Finish the setup below, in order.
Run each step, check it worked, and stop to ask the user when a step says **user**.
Ask before every `sudo` command, and before any push. Skip a step that's already done.

1. **Update.** Run `update` (`nh os switch --update`). If the build fails, show the error and stop.
2. **Syncthing.** Get this laptop's device ID: `syncthing cli show system | grep myID`.
   **User:** accept that device on `m19182-server`'s Syncthing page and share the folders
   `misc`, `mymusic`, `obsidian` and `photoshard` with it. Then accept the folder shares locally
   (`http://127.0.0.1:8384`, or `syncthing cli`) at these paths:
   `misc` → `~/Documents/misc`, `mymusic` → `~/Music`, `obsidian` → `~/Documents/obsidian-19182`,
   `photoshard` → `~/Pictures/hard`. Wait until `~/Documents/misc/vault.kdbx` exists.
3. **Secrets.** Run `~/dotfiles/bin/vault-restore` (the vault has no master password).
   It restores `~/.ssh`, `~/.aws`, the AWS VPN profile, the WireGuard configs, `~/.config/secrets.env` and the Beszel token.
   Then `sudo systemctl restart beszel-agent` and check `systemctl status beszel-agent` is active.
4. **Check SSH.** `ssh -T git@github.com` should greet `mateo19182`.
5. **Tools.** `mise install`.
6. **VPNs.** **User:** `sudo tailscale up` (opens a login link) and `mullvad account login`
   (asks for the account number). Then `vpn-import` each file in `~/.config/wireguard` (Proton, AirVPN);
   they appear in the bar's VPN Manager widget.
7. **Repos.** **User:** say which repos to clone into `~/Work/{zepo,tribo,personal}`. Clone them with SSH URLs,
   then run `vault-restore` again so their `.env` files come back. It lists any that still wait for a folder.
8. **Keyring.** Apps keep secrets in GNOME Keyring. The first app that stores one asks for a password for the new
   keyring: **user** leaves it empty (twice) so it opens by itself at login. Keep this single keyring as the default;
   never create a password-protected one or move the `default` alias, or apps mint new keys and get logged out. Check: `echo ok | secret-tool store --label=check check 1 && secret-tool lookup check 1 && secret-tool clear check 1` prints `ok`.
9. **Agent config.** canonfig Follower of `m19182-server` (README of the `agents-config` repo).
   `canonfig doctor --no-input`: credentials must pass (needs the keyring from step 8).
   On the server, `canonfig source list`: revoke any older `zbook`/laptop follower the user no longer boots, then create an invitation:
   `canonfig source invite --endpoint https://m19182.tail5196fa.ts.net:17342 --output ~/canonfig-invite --expires 15m --group canonfig:secrets`.
   Copy it here with `scp` (never print it), then `canonfig follower enroll --stdin --name zbook < canonfig-invite`,
   delete the file on both machines, `canonfig sync --plan`, show it, `canonfig sync --apply` after a yes,
   and `canonfig schedule set daily@09:00`. Each agent signs in to Executor the first time it uses it.
10. **Logins.** **User** signs in; check each one afterwards.
    - GitHub CLI: `gh auth login` (GitHub.com, SSH, browser); check `gh auth status`.
    - Agents: `claude` (`/login`), `codex login`, `opencode auth login`, `cursor-agent login`, `amp login`, `pi` (`/login`).
      Executor asks for a browser sign-in the first time each agent uses it.
    - T3 Code: open it from the launcher. It drives the agent CLIs above, so they must be signed in first;
      check each provider shows as ready in its settings.
    - AWS: `aws sso login --profile <profile>` (profiles in `~/.aws/config`), or `awsp <profile>`.
    - Chrome: sign in to Google and turn on sync (bookmarks, passwords, extensions). The web apps use this profile.
    - Apps, opened from the launcher: Slack, Telegram, Signal (link from the phone), Discord, Spotify,
      Obsidian (open the folder `~/Documents/obsidian-19182`), Bitwig (account sign-in), Claude Desktop, ChatGPT, Steam.
11. **AWS VPN Client.** **User:** File → Manage Profiles → Add `~/.config/aws-vpn-client/zepo-aws.ovpn`,
   then connect once and finish the SSO login.
12. **Checks.** `hex status` (model ready), `systemctl --user --failed` and `systemctl --failed` (both empty).
    Report anything that isn't fine.
13. **Old devices.** **User**, once this laptop works: remove the old laptop entries on the server's Syncthing page,
    in the Tailscale admin page and in Mullvad's device list, and revoke old canonfig followers (step 9).

When done, give the user a short list: what's finished, and anything still for them.
