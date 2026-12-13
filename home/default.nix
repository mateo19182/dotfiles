{
  config,
  inputs,
  lib,
  pkgs,
  user,
  ...
}:
let
  agents = inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system};
  # Live links into the repo: edits apply without a rebuild.
  link = path: config.lib.file.mkOutOfStoreSymlink "${user.dotfiles}/${path}";
  # Electron doesn't recognise Hyprland, so it stores secrets as plain text instead of in the
  # Secret Service (GNOME Keyring). The flag makes it use the Secret Service.
  withSecretService =
    pkg: bin:
    pkgs.symlinkJoin {
      inherit (pkg) name;
      paths = [ pkg ];
      nativeBuildInputs = [ pkgs.makeWrapper ];
      postBuild = "wrapProgram $out/bin/${bin} --add-flags --password-store=gnome-libsecret";
    };
in
{
  imports = [
    ./shell.nix
    ./desktop.nix
    ./webapps.nix
    inputs.nix-flatpak.homeManagerModules.nix-flatpak
  ];

  services.flatpak.packages = [ "com.stremio.Stremio" ];

  home = {
    username = user.name;
    homeDirectory = "/home/${user.name}";
    stateVersion = "26.11";

    packages = with pkgs; [
      # CLI basics
      eza
      bat
      fd
      ripgrep
      fzf
      jq
      yq-go
      btop
      fastfetch
      tldr
      dust
      duf
      _7zz
      unzip
      wget
      inetutils
      whois
      socat
      tree
      man-pages
      gum
      libsecret # secret-tool: the vault wrapper and canonfig secrets
      imagemagick
      ffmpeg
      yt-dlp
      tesseract
      libqalculate
      qrencode
      zbar
      ddcutil

      # Dev
      neovim
      tmux
      gcc
      gnumake
      pkg-config
      gh
      docker-compose
      docker-buildx
      awscli2
      ssm-session-manager-plugin
      terraform
      vscode
      code-cursor
      zed-editor
      asciinema
      tree-sitter
      nil
      nixfmt
      nvd
      nix-output-monitor

      # Coding agents, updated daily by numtide.
      agents.claude-code
      agents.codex
      agents.amp
      agents.cursor-agent
      agents.pi
      agents.t3code # `t3` CLI, for the terminal and remote use
      (withSecretService agents.t3code-desktop "t3code-desktop")

      # Terminals
      ghostty

      # Browsers
      google-chrome
      firefox

      # Communication
      slack
      signal-desktop
      telegram-desktop
      discord

      # AI apps
      (withSecretService agents.claude-desktop "claude-desktop")
      chatgpt
      lmstudio

      # Media & office
      mpv
      imv
      obs-studio
      kdePackages.kdenlive
      spotify
      libreoffice
      calibre
      # Obsidian 1.15.1 ships Electron 43; on nixpkgs' Electron 45 it pops up a "reading 'origin'"
      # error at every start. Don't run the official build in steam-run instead: its sandbox has a
      # private /tmp, so links it opens start a second Chrome on the same profile and log you out.
      (obsidian.override { electron = electron_43; })
      pinta
      kdePackages.okular
      nautilus
      sushi
      file-roller
      gnome-disk-utility

      # Audio production
      bitwig-studio
      vital
      vcv-rack
      yabridge
      yabridgectl
      wineWow64Packages.stagingFull

      # Network & security
      (callPackage ../pkgs/rustdesk-bin.nix { })
      freerdp
      networkmanagerapplet
      trezor-suite

      # Finance
      beancount
    ];

    sessionVariables = {
      BROWSER = "google-chrome-stable";
    };

    sessionPath = [
      "$HOME/.local/bin"
      "$HOME/go/bin"
      "$HOME/.lmstudio/bin"
    ];
  };

  # App configs stay as plain files in the repo.
  # Per-file links: home-manager also writes ~/.config/hypr/hypridle.conf.
  xdg.configFile = {
    "hypr/hyprland.lua".source = link ".config/hypr/hyprland.lua";
    "hypr/lib.lua".source = link ".config/hypr/lib.lua";
    "hypr/defaults.lua".source = link ".config/hypr/defaults.lua";
    "hypr/monitors.lua".source = link ".config/hypr/monitors.lua";
    "hypr/input.lua".source = link ".config/hypr/input.lua";
    "hypr/looknfeel.lua".source = link ".config/hypr/looknfeel.lua";
    "hypr/windows.lua".source = link ".config/hypr/windows.lua";
    "hypr/autostart.lua".source = link ".config/hypr/autostart.lua";
    "hypr/bindings.lua".source = link ".config/hypr/bindings.lua";
    "ghostty/config".source = link ".config/ghostty/config";
    "tmux/tmux.conf".source = link ".config/tmux/tmux.conf";
    "git/config".source = link ".config/git/config";
    "starship.toml".source = link ".config/starship.toml";
    "mise/config.toml".source = link ".config/mise/config.toml";
    "nvim".source = link ".config/nvim";
  };

  # Spanish layout for ANSI keyboards, used as kb_layout in hypr/input.lua.
  xdg.configFile."xkb/symbols/es-ansi".source = link ".config/xkb/symbols/es-ansi";

  home.file.".local/bin/linkwarden-add".source = link "bin/linkwarden-add";

  # Bitwig projects reference Vital by this path.
  home.file.".clap/Vital.clap".source = "${pkgs.vital}/lib/clap/Vital.clap";

  programs = {
    home-manager.enable = true;
    # Opens vault.kdbx by hand. Apps keep secrets in GNOME Keyring (nixos/desktop.nix):
    # as their Secret Service, KeePassXC crashed whenever an app asked while it was locked.
    keepassxc.enable = true;
    zoxide.enable = true;
    direnv = {
      enable = true;
      nix-direnv.enable = true;
    };
    mise = {
      enable = true;
      enableBashIntegration = true;
    };
  };

  services = {
    syncthing.enable = true;
    ssh-agent.enable = true;
    udiskie = {
      enable = true;
      automount = true;
      notify = false;
      tray = "never";
    };
  };

  # canonfig writes its sync unit with a Debian-style PATH; NixOS keeps secret-tool in the user profile.
  xdg.configFile."systemd/user/canonfig-sync.service.d/nixos-path.conf".text = ''
    [Service]
    Environment=PATH=%h/.local/share/mise/installs/node/24.22.3/bin:/etc/profiles/per-user/${user.name}/bin:/run/current-system/sw/bin
  '';

  # Hourly refresh of the Tribo Brain reader copy (`brain.py install --no-schedule`: no cron on NixOS).
  systemd.user = {
    services.tribo-brain-update = {
      Unit.Description = "Update the Tribo Brain reader copy";
      Service = {
        Type = "oneshot";
        Environment = [
          "PATH=${lib.makeBinPath [ pkgs.git pkgs.gh pkgs.python3 ]}"
          "GIT_TERMINAL_PROMPT=0"
        ];
        ExecStart = "${pkgs.python3}/bin/python3 %h/.local/share/tribo-brain/brain.py update";
      };
    };
    timers.tribo-brain-update = {
      Unit.Description = "Hourly Tribo Brain update";
      Timer = {
        OnCalendar = "hourly";
        Persistent = true;
      };
      Install.WantedBy = [ "timers.target" ];
    };
  };

  xdg = {
    enable = true;
    # uwsm starts these with the session.
    autostart.enable = true;
    userDirs = {
      enable = true;
      createDirectories = true;
    };
  };
}
