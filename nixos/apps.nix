# System-level apps and services. Per-user apps live in home/.
{
  config,
  inputs,
  pkgs,
  user,
  ...
}:
let
  # Imports a WireGuard config (Proton, AirVPN) into NetworkManager, where the bar's VPN Manager
  # lists it, and keeps a copy in ~/.config/wireguard for pre-install-vault.
  vpn-import = pkgs.writeShellApplication {
    name = "vpn-import";
    runtimeInputs = [ pkgs.networkmanager ];
    text = ''
      if [ $# -lt 1 ] || [ $# -gt 2 ]; then
        echo "usage: vpn-import <file.conf> [name]   (name: up to 15 of A-Z a-z 0-9 _ -, e.g. proton-es)" >&2
        exit 1
      fi
      file=$1
      name=''${2:-$(basename "$file" .conf)}
      if ! [[ $name =~ ^[A-Za-z0-9_-]{1,15}$ ]]; then
        echo "bad name '$name': it becomes the interface name, so up to 15 of A-Z a-z 0-9 _ -" >&2
        exit 1
      fi
      if nmcli -t -f NAME connection show | grep -qxF "$name"; then
        echo "'$name' already exists; remove it first with: nmcli connection delete $name" >&2
        exit 1
      fi

      keep="$HOME/.config/wireguard/$name.conf"
      install -D -m 600 "$file" "$keep.new" && mv "$keep.new" "$keep"

      nmcli connection import type wireguard file "$keep"
      # The VPN's DNS answers every query while it's up (no leaks to the Wi-Fi's resolver);
      # Tailscale's MagicDNS keeps its own domain. VPN Manager decides when it connects.
      nmcli connection modify "$name" connection.autoconnect no \
        ipv4.dns-priority -50 ipv4.dns-search "~." ipv6.dns-priority -50 ipv6.dns-search "~."
      echo "imported '$name'; connect it from the bar's VPN Manager"
    '';
  };
in
{
  imports = [
    inputs.autofirma-nix.nixosModules.default
    inputs.awsvpnclient-nix.nixosModules.default
  ];

  # Work VPN. Import the profile (~/.config/aws-vpn-client/zepo-aws.ovpn) in the app.
  services.awsvpnclient.enable = true;

  # Reports to the Beszel hub on the server. The agent token stays out of git:
  # /etc/beszel/agent.env holds TOKEN=... (see INSTALL.md).
  services.beszel.agent = {
    enable = true;
    environment = {
      HUB_URL = "https://stats.m19182.dev";
      KEY = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAINVvbKwkwbWkI9zjVPq6/Z1eod2nSkEXwFVaNZ7vG5iA";
      LISTEN = "45876";
    };
    environmentFile = "/etc/beszel/agent.env";
  };

  networking = {
    networkmanager = {
      enable = true;
      plugins = [ pkgs.networkmanager-openvpn ];
      # One way out at a time: bringing up a Proton/AirVPN tunnel drops the Tailscale exit node.
      dispatcherScripts = [
        {
          source = pkgs.writeShellScript "vpn-drops-exit-node" ''
            [ "$2" = up ] || [ "$2" = vpn-up ] || exit 0
            case $(${pkgs.networkmanager}/bin/nmcli -g connection.type connection show uuid "$CONNECTION_UUID") in
              wireguard | vpn) ${config.services.tailscale.package}/bin/tailscale set --exit-node= ;;
            esac
          '';
        }
      ];
    };
    firewall = {
      enable = true;
      # LocalSend
      allowedTCPPorts = [ 53317 ];
      allowedUDPPorts = [ 53317 ];
      # Tailscale + Mullvad route asymmetrically.
      checkReversePath = "loose";
      trustedInterfaces = [ "tailscale0" ];
    };
  };

  services = {
    resolved.enable = true;
    tailscale = {
      enable = true;
      useRoutingFeatures = "client";
      # Lets the bar's Tailnet widget switch exit nodes without sudo.
      extraSetFlags = [ "--operator=${user.name}" ];
    };
    mullvad-vpn = {
      enable = true;
      gui.enable = true;
    };
    flatpak.enable = true;
    trezord.enable = true;
  };

  environment.systemPackages = [ vpn-import ];

  virtualisation.docker = {
    enable = true;
    autoPrune.enable = true;
  };

  programs = {
    steam = {
      enable = true;
      remotePlay.openFirewall = true;
      localNetworkGameTransfers.openFirewall = true;
    };
    gamemode.enable = true;

    autofirma = {
      enable = true;
      # Upstream's Maven dependency hashes drift; pin the ones that changed. When a
      # build fails with "hash mismatch", put the "got:" hash here.
      package =
        (inputs.autofirma-nix.lib.mkAutofirma pkgs {
          maven-dependencies-hash = {
            "autofirma.clienteafirma".hash = "sha256-fWpSqMtG3iYTxbd8XMxI/tukcthdeBcGY/ZrI8ZDt5M=";
            "autofirma.clienteafirma.dependencies.jmulticard".hash =
              "sha256-K63gBzsQiKMkpD27kFa6AGk/bcaIOxRxXNWLEff/Xac=";
            "autofirma.clienteafirma.dependencies.clienteafirma-external".hash =
              "sha256-bSW7wR6XOSW4pjdznSVE1tHWKNdsn3UQPwx2Hz94ftU=";
          };
        }).autofirma;
      firefoxIntegration.enable = true;
    };
    configuradorfnmt.enable = true;

    localsend.enable = true;
  };
}
