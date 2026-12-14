# PipeWire plus what Bitwig/yabridge need for low-latency work.
{ pkgs, user, ... }:
let
  bid = pkgs.callPackage ../pkgs/bid.nix { };
in
{
  services.pulseaudio.enable = false;
  security.rtkit.enable = true;

  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;
    wireplumber.enable = true;
    # UCM labels the iD14's DAW 1-2 "Headphones" and 3-4 "Monitor Output 1-2"; name them by channel.
    wireplumber.extraConfig."51-audient-id14-names"."monitor.alsa.rules" =
      let
        id14 = "Audient_Audient_iD14-00.HiFi";
        name = node: description: {
          matches = [ { "node.name" = node; } ];
          actions.update-props = {
            "node.description" = description;
            "node.nick" = description;
          };
        };
      in
      [
        (name "alsa_output.usb-${id14}__Headphones__sink" "iD14 Out 1-2")
        (name "alsa_output.usb-${id14}__Line__sink" "iD14 Out 3-4")
        (name "alsa_input.usb-${id14}__Mic1__source" "iD14 In 1")
        (name "alsa_input.usb-${id14}__Mic2__source" "iD14 In 2")
      ];
  };

  # Equivalent of Arch's realtime-privileges group.
  users.groups.realtime = { };
  users.users.${user.name}.extraGroups = [ "realtime" ];
  security.pam.loginLimits = [
    {
      domain = "@realtime";
      type = "-";
      item = "rtprio";
      value = "98";
    }
    {
      domain = "@realtime";
      type = "-";
      item = "memlock";
      value = "unlimited";
    }
  ];
  # BiD talks to the iD14 over USB; its rule gives the logged-in user access.
  services.udev.packages = [ bid ];
  services.udev.extraRules = ''
    KERNEL=="rtc0", GROUP="realtime"
    KERNEL=="hpet", GROUP="realtime"
    DEVPATH=="/devices/virtual/misc/cpu_dma_latency", OWNER="root", GROUP="realtime", MODE="0660"
  '';

  environment.systemPackages = with pkgs; [
    bid
    pavucontrol
    wiremix
    pamixer
    playerctl
  ];
}
