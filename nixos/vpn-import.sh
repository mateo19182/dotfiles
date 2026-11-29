# Adds a WireGuard config (Proton, AirVPN) to NetworkManager, where the bar's VPN Manager lists it,
# and keeps a copy in ~/.config/wireguard for pre-install-vault.
# Built with `nmcli connection add`, not `import`: import connects at once, before autoconnect can be
# turned off, and two full tunnels up together cut the network.
if [ $# -lt 1 ] || [ $# -gt 2 ]; then
  echo "usage: vpn-import <file.conf> [name]   (name: up to 15 of A-Z a-z 0-9 _ -, e.g. proton-es)" >&2
  exit 1
fi
file=$1
name=${2:-$(basename "$file" .conf)}
if ! [[ $name =~ ^[A-Za-z0-9_-]{1,15}$ ]]; then
  echo "bad name '$name': it becomes the interface name, so up to 15 of A-Z a-z 0-9 _ -" >&2
  exit 1
fi
if nmcli -t -f NAME connection show | grep -qxF "$name"; then
  echo "'$name' already exists; remove it first with: nmcli connection delete $name" >&2
  exit 1
fi
if [ "$(grep -c '^\[Peer\]' "$file")" != 1 ]; then
  echo "expected exactly one [Peer] in $file" >&2
  exit 1
fi

# get SECTION KEY: value of KEY in [SECTION], spaces removed.
get() {
  awk -v s="[$1]" -v k="$2" '
    /^\[/ { sec = $0 }
    sec == s && $0 ~ "^" k "[ \t]*=" { sub(/^[^=]*=[ \t]*/, ""); gsub(/[ \t]/, ""); print; exit }
  ' "$file"
}
# split LIST FAMILY: comma list -> the IPv4 (4) or IPv6 (6) entries, comma-joined.
split() {
  tr ',' '\n' <<<"$1" | if [ "$2" = 6 ]; then grep ':'; else grep -v ':'; fi | paste -sd, -
}

key=$(get Interface PrivateKey)
addrs=$(get Interface Address)
dns=$(get Interface DNS)
mtu=$(get Interface MTU)
peer=$(get Peer PublicKey)
psk=$(get Peer PresharedKey)
endpoint=$(get Peer Endpoint)
allowed=$(get Peer AllowedIPs)
keepalive=$(get Peer PersistentKeepalive)
if [ -z "$key" ] || [ -z "$addrs" ] || [ -z "$peer" ] || [ -z "$endpoint" ] || [ -z "$allowed" ]; then
  echo "$file lacks PrivateKey, Address, PublicKey, Endpoint or AllowedIPs" >&2
  exit 1
fi

peer_opts="$peer endpoint=$endpoint allowed-ips=${allowed//,/;}"
[ -n "$keepalive" ] && peer_opts+=" persistent-keepalive=$keepalive"
[ -n "$psk" ] && peer_opts+=" preshared-key=$psk preshared-key-flags=0"

args=(type wireguard con-name "$name" ifname "$name" connection.autoconnect no
  wireguard.private-key "$key" wireguard.peers "$peer_opts")
[ -n "$mtu" ] && args+=(wireguard.mtu "$mtu")
# The VPN's DNS answers every query while it's up (no leaks to the Wi-Fi's resolver);
# Tailscale's MagicDNS keeps its own domain.
for fam in 4 6; do
  a=$(split "$addrs" $fam)
  if [ -z "$a" ]; then
    args+=("ipv$fam.method" disabled)
    continue
  fi
  args+=("ipv$fam.method" manual "ipv$fam.addresses" "$a" "ipv$fam.dns-search" "~." "ipv$fam.dns-priority" -50)
  d=$(split "$dns" $fam)
  [ -n "$d" ] && args+=("ipv$fam.dns" "$d")
done

keep="$HOME/.config/wireguard/$name.conf"
if [ "$(realpath -m "$file")" != "$(realpath -m "$keep")" ]; then
  install -D -m 600 "$file" "$keep"
fi
nmcli connection add "${args[@]}" >/dev/null
echo "added '$name' (off); connect it from the bar's VPN Manager"
