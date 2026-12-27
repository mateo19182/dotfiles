# System-level apps and services. Per-user apps live in home/.
{
  config,
  inputs,
  pkgs,
  user,
  ...
}:
let
  vpn-import = pkgs.writeShellApplication {
    name = "vpn-import";
    runtimeInputs = [ pkgs.networkmanager ];
    text = builtins.readFile ./vpn-import.sh;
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
      # One way out at a time: a Proton/AirVPN tunnel coming up drops the Tailscale exit node and
      # any other tunnel (two full tunnels together cut the network).
      dispatcherScripts = [
        {
          source = pkgs.writeShellScript "one-vpn-at-a-time" ''
            [ "$2" = up ] || [ "$2" = vpn-up ] || exit 0
            nmcli=${pkgs.networkmanager}/bin/nmcli
            case $($nmcli -g connection.type connection show uuid "$CONNECTION_UUID") in
              wireguard | vpn) ;;
              *) exit 0 ;;
            esac
            ${config.services.tailscale.package}/bin/tailscale set --exit-node=
            $nmcli -t -f UUID,TYPE connection show --active | while IFS=: read -r uuid type; do
              case $type in
                wireguard | vpn) [ "$uuid" = "$CONNECTION_UUID" ] || $nmcli connection down uuid "$uuid" ;;
              esac
            done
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
      # Frozen too, or it is rebuilt against the new CA bundle and refetches the changed certs.
      truststore.package =
        let
          system = pkgs.stdenv.hostPlatform.system;
          cacert = inputs.autofirma-nix.inputs.nixpkgs.legacyPackages.${system}.cacert.override {
            blacklist = [ "Comodo AAA Services root" ]; # same as NixOS (CVE-2026-111943)
            extraCertificateFiles = [ ];
            extraCertificateStrings = [ ];
          };
          frozen = inputs.autofirma-nix.packages.${system}.autofirma-truststore.override {
            caBundle = "${cacert}/etc/ssl/certs/ca-bundle.crt";
          };
        in
        frozen // { override = _: frozen; };
      # Upstream's Maven dependency hashes drift; pin the ones that changed. When a
      # build fails with "hash mismatch", put the "got:" hash here.
      package =
        (inputs.autofirma-nix.lib.mkAutofirma
          inputs.autofirma-nix.inputs.nixpkgs.legacyPackages.${pkgs.stdenv.hostPlatform.system}
          {
            maven-dependencies-hash = {
              "autofirma.clienteafirma".hash = "sha256-fWpSqMtG3iYTxbd8XMxI/tukcthdeBcGY/ZrI8ZDt5M=";
              "autofirma.clienteafirma.dependencies.jmulticard".hash =
                "sha256-K63gBzsQiKMkpD27kFa6AGk/bcaIOxRxXNWLEff/Xac=";
              "autofirma.clienteafirma.dependencies.clienteafirma-external".hash =
                "sha256-bSW7wR6XOSW4pjdznSVE1tHWKNdsn3UQPwx2Hz94ftU=";
            };
          }
        ).autofirma;
      firefoxIntegration.enable = true;
    };
    configuradorfnmt.enable = true;

    localsend.enable = true;
  };
}
