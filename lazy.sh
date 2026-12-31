#!/bin/bash
set -euo pipefail

# ─────────────────────────────────────────────────────
# Lazy VPN - One-script VPN server setup for Ubuntu
# https://github.com/samsesh/lazy-vpn
# ─────────────────────────────────────────────────────

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
BOLD='\033[1m'
NC='\033[0m' # No Color

# Configurable defaults (override via environment when launching the script)
DOCKER_ROOT="${DOCKER_ROOT:-/docker}"
TMP_ROOT="${TMP_ROOT:-/tmp/lazy}"
PROXY_USER="${PROXY_USER:-lazyvpn}"
PROXY_PASS="${PROXY_PASS:-lazyvpn}"
GOST_INSTALL_URL="https://github.com/samsesh/gost/raw/master/install.sh"
CFWARP_INSTALL_URL="https://gitlab.com/rwkgyg/CFwarp/raw/main/CFwarp.sh"
WARP_PROXY_INSTALL_URL="https://gist.githubusercontent.com/hamid-gh98/dc5dd9b0cc5b0412af927b1ccdb294c7/raw/install_warp_proxy.sh"
MTPROXYMAX_INSTALL_URL="https://raw.githubusercontent.com/SamNet-dev/MTProxyMax/main/install.sh"

clear_screen() { command clear 2>/dev/null || true; }
valid_port()   { [[ "$1" =~ ^[0-9]+$ ]] && (( "$1" >= 1 && "$1" <= 65535 )); }

print_header() {
    clear_screen
    echo -e "${CYAN}${BOLD}"
    echo "╔══════════════════════════════════════════╗"
    echo "║           Lazy VPN Installer             ║"
    echo "║      One-script VPN setup for Ubuntu     ║"
    echo "╚══════════════════════════════════════════╝"
    echo -e "${NC}"
}

print_info()    { echo -e "${GREEN}[INFO]${NC} $1"; }
print_warn()    { echo -e "${YELLOW}[WARN]${NC} $1"; }
print_error()   { echo -e "${RED}[ERROR]${NC} $1"; }
print_success() { echo -e "${GREEN}[OK]${NC} $1"; }
print_section() { echo -e "\n${BOLD}${BLUE}── $1 ──${NC}"; }

check_root() {
    if [[ "$EUID" -ne 0 ]]; then
        print_error "This script must be run as root. Use: sudo bash lazy.sh"
        exit 1
    fi
}

check_os() {
    if [[ ! -f /etc/os-release ]]; then
        print_error "Cannot detect OS. /etc/os-release not found."
        exit 1
    fi

    # shellcheck source=/dev/null
    . /etc/os-release
    DISTRO="${ID:-unknown}"
    DISTRO_LIKE="${ID_LIKE:-$ID}"

    case "$DISTRO" in
        ubuntu|debian|linuxmint|pop)
            PKG_MANAGER="apt-get"
            ;;
        fedora|rhel|centos|rocky|alma)
            PKG_MANAGER="dnf"
            ;;
        arch|manjaro|endeavouros)
            PKG_MANAGER="pacman"
            ;;
        opensuse*|sles)
            PKG_MANAGER="zypper"
            ;;
        alpine)
            PKG_MANAGER="apk"
            ;;
        *)
            if grep -qiE 'debian|ubuntu' <<< "$DISTRO_LIKE"; then
                PKG_MANAGER="apt-get"
            elif grep -qiE 'rhel|fedora' <<< "$DISTRO_LIKE"; then
                PKG_MANAGER="dnf"
            else
                print_warn "Unsupported distro: $DISTRO. Proceed with caution."
                PKG_MANAGER="apt-get"
            fi
            ;;
    esac

    print_info "Detected: ${PRETTY_NAME:-$DISTRO} (package manager: $PKG_MANAGER)"
}

install_pkg() {
    local pkg
    for pkg in "$@"; do
        case "$PKG_MANAGER" in
            apt-get) apt-get install -y "$pkg" &>/dev/null ;;
            dnf)     dnf install -y "$pkg" &>/dev/null ;;
            pacman)  pacman -S --noconfirm "$pkg" &>/dev/null ;;
            zypper)  zypper install -y "$pkg" &>/dev/null ;;
            apk)     apk add "$pkg" &>/dev/null ;;
        esac
    done
}

check_dependencies() {
    local deps=("curl" "wget" "git")
    for dep in "${deps[@]}"; do
        if ! command -v "$dep" &>/dev/null; then
            print_info "Installing $dep..."
            install_pkg "$dep"
        fi
    done
    # Scripts downloaded here run as root, so never reuse a dir someone else controls.
    if [[ -L "$TMP_ROOT" || ( -e "$TMP_ROOT" && ! -O "$TMP_ROOT" ) ]]; then
        print_error "$TMP_ROOT is a symlink or owned by another user; remove it or set TMP_ROOT."
        exit 1
    fi
    mkdir -p "$TMP_ROOT"
    chmod 700 "$TMP_ROOT"
}

# ─────────────────────────────────────────────────────
# VPN Detection
# ─────────────────────────────────────────────────────
scan_vpn_services() {
    local found=0

    # Systemd services
    local services=("wg-quick@wg0" "wireguard" "openvpn" "ocserv" "x-ui" "3x-ui"
                     "pritunl" "softether" "hysteria" "naiveproxy")

    for svc in "${services[@]}"; do
        if systemctl is-active --quiet "$svc" 2>/dev/null; then
            print_warn "Running service: $svc"
            found=1
        fi
    done

    # Docker containers
    if command -v docker &>/dev/null; then
        local containers
        containers=$(docker ps --format '{{.Names}} {{.Image}}' 2>/dev/null || true)
        if [[ -n "$containers" ]]; then
            while IFS= read -r line; do
                local name image
                name=$(echo "$line" | awk '{print $1}')
                image=$(echo "$line" | awk '{print $2}')
                case "$image" in
                    *x-ui*|*alireza*|*mhsanaei*)
                        print_warn "Running Docker container: $name ($image)"
                        found=1 ;;
                    *wireguard*|*wg*)
                        print_warn "Running Docker container: $name ($image)"
                        found=1 ;;
                    *openvpn*)
                        print_warn "Running Docker container: $name ($image)"
                        found=1 ;;
                    *ocserv*|*openconnect*)
                        print_warn "Running Docker container: $name ($image)"
                        found=1 ;;
                    *marzban*)
                        print_warn "Running Docker container: $name ($image)"
                        found=1 ;;
                    *3proxy*)
                        print_warn "Running Docker container: $name ($image)"
                        found=1 ;;
                    *hysteria*)
                        print_warn "Running Docker container: $name ($image)"
                        found=1 ;;
                esac
            done <<< "$containers"
        fi
    fi

    # Listening ports (common VPN ports)
    local ports
    ports=$(ss -tlnp 2>/dev/null | awk 'NR>1 {print $4}' | sed -n 's/.*:\([0-9][0-9]*\)$/\1/p' | sort -un)
    local vpn_ports=("51820" "1194" "443" "8443" "54321" "2053" "8080" "3128" "1080")
    local used_ports=()
    for vp in "${vpn_ports[@]}"; do
        if grep -qx "$vp" <<< "$ports"; then
            used_ports+=("$vp")
        fi
    done

    if [[ ${#used_ports[@]} -gt 0 ]]; then
        echo ""
        print_section "Ports in use (possible VPN services)"
        echo "  ${used_ports[*]}"
    fi

    if [[ $found -eq 0 ]] && [[ ${#used_ports[@]} -eq 0 ]]; then
        print_info "No existing VPN services detected."
    fi

    return $found
}

confirm_install() {
    local service="$1"
    echo ""
    print_warn "Existing VPN services detected above."
    read -r -p "Continue installing $service? (y/N): " confirm || return 1
    [[ "$confirm" =~ ^[Yy]$ ]] || return 1
    return 0
}

# ─────────────────────────────────────────────────────
# Docker Management
# ─────────────────────────────────────────────────────
docker_check() {
    if command -v docker &>/dev/null; then
        print_info "Docker is already installed (v$(docker --version | awk '{print $3}' | tr -d ','))"
        return 0
    fi

    print_info "Installing Docker..."
    curl -sSL https://get.docker.com | sh
    systemctl enable docker &>/dev/null
    systemctl start docker
    sleep 3
    print_info "Docker installed successfully!"
}

# ─────────────────────────────────────────────────────
# System Info
# ─────────────────────────────────────────────────────
show_ip_info() {
    print_section "IP Information"
    local local_ip public_ipv4 public_ipv6 ipv6
    local_ip=$(hostname -I | awk '{print $1}')
    public_ipv4=$(curl -s --max-time 5 https://api.ipify.org || echo "N/A")
    public_ipv6=$(curl -6s --max-time 5 https://api6.ipify.org || echo "N/A")
    ipv6=$(ip -6 addr show dev eth0 2>/dev/null | awk '/inet6/ {print $2}' | head -1)
    ipv6="${ipv6:-Not assigned}"

    echo "  Local IP:        $local_ip"
    echo "  Public IPv4:     $public_ipv4"
    echo "  Public IPv6:     $public_ipv6"
    echo "  IPv6 Subnet:     $ipv6"
}

show_system_info() {
    print_section "System Information"
    echo "  OS:              $(grep PRETTY_NAME /etc/os-release | cut -d'"' -f2)"
    echo "  Kernel:          $(uname -r)"
    echo "  Architecture:    $(uname -m)"
    echo "  Hostname:        $(hostname)"
    echo ""
    print_section "Memory"
    free -h | awk 'NR==1{print "  "$0} NR==2{print "  "$0}'
    echo ""
    print_section "Disk"
    df -h / | awk 'NR==1{print "  "$0} NR==2{print "  "$0}'
}

# ─────────────────────────────────────────────────────
# VPN Server Menu
# ─────────────────────────────────────────────────────
menu_xray() {
    while true; do
        clear_screen
        print_header
        scan_vpn_services || true
        echo ""
        echo -e "${BOLD}Xray & Proxy Solutions${NC}"
        echo ""
        echo "  1)  Back"
        echo "  2)  X-UI (alireza0)"
        echo "  3)  X-UI (alireza0) [Docker]"
        echo "  4)  3X-UI (Sanaei)"
        echo "  5)  3X-UI (Sanaei) [Docker]"
        echo "  6)  X-UI (Kafka) [English]"
        echo "  7)  X-UI (Chinese)"
        echo "  8)  X-UI (Chinese) [Docker]"
        echo "  9)  Hiddify"
        echo " 10)  ShadowSocksR"
        echo " 11)  Hi Hysteria"
        echo " 12)  NaiveProxy"
        echo " 13)  Xray Reality"
        echo " 14)  Marzban [Docker]"
        echo ""
        read -r -p "Select option: " choice || return 0
        case $choice in
            1) return ;;
            2)
                if confirm_install "X-UI (alireza0)"; then
                    print_info "Installing X-UI (alireza0)..."
                    bash <(curl -Ls https://raw.githubusercontent.com/alireza0/x-ui/master/install.sh)
                fi
                ;;
            3)
                if confirm_install "X-UI (Docker)"; then
                    docker_check
                    mkdir -p "$DOCKER_ROOT/x-ui"
                    docker run -itd \
                        -p 54321:54321 -p 443:443 -p 80:80 \
                        -e XRAY_VMESS_AEAD_FORCED=false \
                        -v "$DOCKER_ROOT/x-ui/db/:/etc/x-ui/" \
                        -v "$DOCKER_ROOT/x-ui/cert/:/root/cert/" \
                        --name x-ui --restart=unless-stopped \
                        alireza7/x-ui:latest
                    print_info "X-UI (Docker) installed. Panel: http://<your-ip>:54321"
                fi
                ;;
            4)
                if confirm_install "3X-UI (Sanaei)"; then
                    print_info "Installing 3X-UI (Sanaei)..."
                    bash <(curl -Ls https://raw.githubusercontent.com/mhsanaei/3x-ui/master/install.sh)
                fi
                ;;
            5)
                if confirm_install "3X-UI (Docker)"; then
                    docker_check
                    mkdir -p "$DOCKER_ROOT/x-ui"
                    docker run -itd \
                        -e XRAY_VMESS_AEAD_FORCED=false \
                        -v "$DOCKER_ROOT/x-ui/db/:/etc/x-ui/" \
                        -v "$DOCKER_ROOT/x-ui/cert/:/root/cert/" \
                        --network=host \
                        --restart=unless-stopped \
                        --name 3x-ui \
                        ghcr.io/mhsanaei/3x-ui:latest
                    print_info "3X-UI (Docker) installed."
                fi
                ;;
            6)
                if confirm_install "X-UI (Kafka)"; then
                    print_info "Installing X-UI (Kafka)..."
                    bash <(curl -Ls https://raw.githubusercontent.com/FranzKafkaYu/x-ui/master/install_en.sh)
                fi
                ;;
            7)
                if confirm_install "X-UI (Chinese)"; then
                    print_info "Installing X-UI (Chinese)..."
                    bash <(curl -Ls https://raw.githubusercontent.com/vaxilu/x-ui/master/install.sh)
                fi
                ;;
            8)
                if confirm_install "X-UI Chinese (Docker)"; then
                    docker_check
                    mkdir -p "$DOCKER_ROOT/x-ui"
                    docker run -itd --network=host \
                        -v "$DOCKER_ROOT/x-ui/db/:/etc/x-ui/" \
                        -v "$DOCKER_ROOT/x-ui/cert/:/root/cert/" \
                        --name x-ui --restart=unless-stopped \
                        enwaiax/x-ui:latest
                    print_info "X-UI Chinese (Docker) installed."
                fi
                ;;
            9)
                if confirm_install "Hiddify"; then
                    print_info "Installing Hiddify..."
                    bash <(curl -fsSL https://raw.githubusercontent.com/hiddify/hiddify-config/main/common/download.sh)
                fi
                ;;
            10)
                if confirm_install "ShadowSocksR"; then
                    print_info "Installing ShadowSocksR..."
                    echo "net.core.default_qdisc=fq" >> /etc/sysctl.conf
                    echo "net.ipv4.tcp_congestion_control=bbr" >> /etc/sysctl.conf
                    sysctl -p &>/dev/null
                    bash <(curl -Ls https://raw.githubusercontent.com/ShadowsocksR-Live/shadowsocksr-native/master/install/ssrn-install.sh)
                fi
                ;;
            11)
                if confirm_install "Hi Hysteria"; then
                    print_info "Installing Hi Hysteria..."
                    bash <(curl -fsSL https://raw.githubusercontent.com/kaecho/Hi_Hysteria/main/server/install.sh)
                fi
                ;;
            12)
                if confirm_install "NaiveProxy"; then
                    print_info "Installing NaiveProxy..."
                    bash <(curl -fsSL https://gitlab.com/rwkgyg/naiveproxy-yg/raw/main/naiveproxy.sh)
                fi
                ;;
            13)
                if confirm_install "Xray Reality"; then
                    print_info "Installing Xray Reality..."
                    bash -c "$(curl -L https://raw.githubusercontent.com/sajjaddg/xray-reality/master/install.sh)"
                fi
                ;;
            14)
                if confirm_install "Marzban"; then
                    menu_marzban
                fi
                ;;
            *) print_error "Invalid option" ;;
        esac
        echo ""
        read -r -p "Press Enter to continue..." || true
    done
}

menu_marzban() {
    print_info "Installing Marzban..."
    docker_check
    # Upstream removed the multi-port example tarball; use the official Docker installer.
    bash -c "$(curl -fsSL https://github.com/Gozargah/Marzban-scripts/raw/master/marzban.sh)" @ install
    print_info "Marzban installed! Config: /opt/marzban (dashboard: http://<your-ip>:8000/dashboard/)"
}

# ─────────────────────────────────────────────────────
# VPN Servers
# ─────────────────────────────────────────────────────
menu_wireguard() {
    while true; do
        clear_screen
        print_header
        scan_vpn_services || true
        echo ""
        echo -e "${BOLD}WireGuard${NC}"
        echo ""
        echo "  1)  Back"
        echo "  2)  Install WireGuard"
        echo "  3)  Install WireGuard [Docker]"
        echo ""
        read -r -p "Select option: " choice || return 0
        case $choice in
            1) return ;;
            2)
                if confirm_install "WireGuard"; then
                    print_info "Installing WireGuard..."
                    bash <(curl -fsSL https://raw.githubusercontent.com/angristan/wireguard-install/master/wireguard-install.sh)
                fi
                ;;
            3)
                if confirm_install "WireGuard (Docker)"; then
                    docker_check
                    print_info "Installing WireGuard (Docker)..."
                    git clone https://github.com/samsesh/wireguard-docker.git "$TMP_ROOT/wg"
                    read -r -p "Install path [$DOCKER_ROOT/wireguard]: " wg_path || return 0
                    wg_path="${wg_path:-$DOCKER_ROOT/wireguard}"
                    read -r -p "Number of peers [10]: " wg_peers || return 0
                    wg_peers="${wg_peers:-10}"
                    read -r -p "Container name [wireguard]: " wg_name || return 0
                    wg_name="${wg_name:-wireguard}"

                    sed -i "s/^FILELOCATION=.*/FILELOCATION=$wg_path/g" "$TMP_ROOT/wg"/.env
                    sed -i "s/^USERPEERS=.*/USERPEERS=$wg_peers/g" "$TMP_ROOT/wg"/.env
                    sed -i "s/^CONTAINERNAME=.*/CONTAINERNAME=$wg_name/g" "$TMP_ROOT/wg"/.env

                    (cd "$TMP_ROOT/wg" && bash install-on-ubuntu.sh)
                    print_info "WireGuard installed! Show QR: docker exec -it $wg_name /app/show-peer 1"
                fi
                ;;
            *) print_error "Invalid option" ;;
        esac
        echo ""
        read -r -p "Press Enter to continue..." || true
    done
}

menu_openvpn() {
    while true; do
        clear_screen
        print_header
        scan_vpn_services || true
        echo ""
        echo -e "${BOLD}OpenVPN${NC}"
        echo ""
        echo "  1)  Back"
        echo "  2)  Install OpenVPN"
        echo "  3)  Install OpenVPN [Docker]"
        echo "  4)  Install OpenVPN (Pritunl)"
        echo ""
        read -r -p "Select option: " choice || return 0
        case $choice in
            1) return ;;
            2)
                if confirm_install "OpenVPN"; then
                    print_info "Installing OpenVPN..."
                    bash <(curl -sSL https://raw.githubusercontent.com/angristan/openvpn-install/master/openvpn-install.sh)
                fi
                ;;
            3)
                if confirm_install "OpenVPN (Docker)"; then
                    docker_check
                    print_info "Installing OpenVPN (Docker)..."
                    read -r -p "Install path [$DOCKER_ROOT/openvpn]: " ovpn_path || return 0
                    ovpn_path="${ovpn_path:-$DOCKER_ROOT/openvpn}"
                    read -r -p "Container name [openvpn]: " ovpn_name || return 0
                    ovpn_name="${ovpn_name:-openvpn}"

                    mkdir -p "$ovpn_path"
                    git clone https://github.com/samsesh/openvpn-dockercompose.git "$ovpn_path"
                    sed -i "s/^container_name:.*/container_name:$ovpn_name/g" "$ovpn_path/docker-compose.yml"

                    (cd "$ovpn_path" && bash fisrtconf.sh && \
                        docker compose run --rm "$ovpn_name" ovpn_initpki && \
                        docker compose up -d "$ovpn_name")

                    print_info "OpenVPN installed! Add user: docker-compose run --rm $ovpn_name easyrsa build-client-full <username> nopass"
                fi
                ;;
            4)
                if confirm_install "Pritunl"; then
                    print_info "Installing Pritunl..."
                    bash <(curl -sSL https://github.com/samsesh/pritunl-install/raw/Localhost/installfromgithub.sh)
                fi
                ;;
            *) print_error "Invalid option" ;;
        esac
        echo ""
        read -r -p "Press Enter to continue..." || true
    done
}

menu_openconnect() {
    while true; do
        clear_screen
        print_header
        scan_vpn_services || true
        echo ""
        echo -e "${BOLD}OpenConnect${NC}"
        echo ""
        echo "  1)  Back"
        echo "  2)  Install OpenConnect"
        echo "  3)  Install OpenConnect [Docker]"
        echo ""
        read -r -p "Select option: " choice || return 0
        case $choice in
            1) return ;;
            2)
                if confirm_install "OpenConnect"; then
                    print_info "Installing OpenConnect..."
                    mkdir -p "$TMP_ROOT" && cd "$TMP_ROOT"
                    wget -N "https://raw.githubusercontent.com/sfc9982/AnyConnect-Server/main/ocserv-en.sh"
                    chmod +x ocserv-en.sh && bash ocserv-en.sh
                fi
                ;;
            3)
                if confirm_install "OpenConnect (Docker)"; then
                    docker_check
                    print_info "Installing OpenConnect (Docker)..."
                    docker build -t ocserv https://github.com/samsesh/ocserv-docker.git
                    read -r -p "Port [443]: " oc_port || return 0
                    oc_port="${oc_port:-443}"
                    valid_port "$oc_port" || { print_error "Port must be between 1 and 65535"; return 0; }
                    docker run --name ocserv --privileged \
                        -p "$oc_port":443 -p "$oc_port":443/udp \
                        -d --restart unless-stopped ocserv
                    print_info "OpenConnect installed! Add user: docker exec -ti ocserv ocpasswd -c /etc/ocserv/ocpasswd <username>"
                fi
                ;;
            *) print_error "Invalid option" ;;
        esac
        echo ""
        read -r -p "Press Enter to continue..." || true
    done
}

# ─────────────────────────────────────────────────────
# AmneziaWG Installer
# ─────────────────────────────────────────────────────
menu_amneziawg() {
    while true; do
        clear_screen
        print_header
        echo -e "${BOLD}AmneziaWG 2.0${NC}"
        echo ""
        echo "  AmneziaWG is an advanced WireGuard fork that mimics"
        echo "  legitimate UDP traffic to bypass DPI systems."
        echo ""
        echo "  1)  Back"
        echo "  2)  Install AmneziaWG kernel module"
        echo "  3)  Check if AmneziaWG is installed"
        echo "  4)  Show setup instructions (via AmneziaVPN app)"
        echo ""
        read -r -p "Select option: " choice || return 0
        case $choice in
            1) return ;;
            2)
                print_info "Installing AmneziaWG kernel module..."
                if grep -q awg <<< "$(lsmod)"; then
                    print_warn "AmneziaWG module already loaded"
                else
                    if ! grep -q linux-headers <<< "$(dpkg -l)"; then
                        print_info "Installing kernel headers..."
                        apt-get install -y linux-headers-"$(uname -r)" &>/dev/null || true
                    fi

                    print_info "Cloning AmneziaWG repository..."
                    git clone https://github.com/amnezia-vpn/amnezia-wg.git "$TMP_ROOT/amnezia-wg"

                    (cd "$TMP_ROOT/amnezia-wg" && make)
                    cp "$TMP_ROOT/amnezia-wg"/amneziawg.ko /lib/modules/"$(uname -r)"/kernel/drivers/net/wireguard/
                    depmod -a
                    modprobe amneziawg

                    print_info "AmneziaWG kernel module installed!"
                    echo ""
                    echo "  Next steps:"
                    echo "    1. Install AmneziaVPN app (>= v4.8.12.9) on your desktop/phone"
                    echo "       Download: https://amnezia.org/downloads"
                    echo "    2. Add your server to the app via SSH"
                    echo "    3. The app will auto-install AmneziaWG 2.0 protocol on the server"
                    echo "    4. Generate client configs and connect"
                    echo ""
                    echo "  Docs: https://docs.amnezia.org/documentation/instructions/new-amneziawg-selfhosted"
                fi
                ;;
            3)
                print_info "Checking AmneziaWG installation..."
                if grep -q awg <<< "$(lsmod)"; then
                    print_info "AmneziaWG kernel module: LOADED"
                    lsmod | grep awg
                else
                    print_warn "AmneziaWG kernel module: NOT LOADED"
                fi
                echo ""
                if command -v awg &>/dev/null; then
                    print_info "AmneziaWG tools: INSTALLED ($(awg --version 2>&1 | head -1))"
                else
                    print_warn "AmneziaWG tools: NOT INSTALLED"
                fi
                echo ""
                if [[ -d /etc/amnezia ]]; then
                    print_info "AmneziaWG config directory: /etc/amnezia"
                    ls /etc/amnezia/ 2>/dev/null
                fi
                ;;
            4)
                clear_screen
                print_section "AmneziaWG 2.0 Server Setup Guide"
                echo ""
                echo "  AmneziaWG 2.0 is installed via the AmneziaVPN desktop app."
                echo "  No manual server-side configuration is needed."
                echo ""
                echo "  Steps:"
                echo "    1. Download AmneziaVPN >= v4.8.12.9"
                echo "       https://amnezia.org/downloads"
                echo ""
                echo "    2. Open the app → click your server connection"
                echo ""
                echo "    3. Click the gear icon (⚙️) → see installed protocols"
                echo ""
                echo "    4. Click the download icon (📥) next to AmneziaWG"
                echo "       → click 'Install'"
                echo ""
                echo "    5. Done! The protocol is now available for sharing."
                echo ""
                echo "  Tip: Change the default port to something below 9999"
                echo "       (e.g., 585 or 1234) to avoid high-port UDP blocks."
                echo ""
                echo "  Docs: https://docs.amnezia.org/documentation/instructions/new-amneziawg-selfhosted"
                echo ""
                ;;
            *) print_error "Invalid option" ;;
        esac
        echo ""
        read -r -p "Press Enter to continue..." || true
    done
}

# ─────────────────────────────────────────────────────
# Censorship Resistance
# ─────────────────────────────────────────────────────
menu_censorship_resistance() {
    while true; do
        clear_screen
        print_header
        echo -e "${BOLD}Censorship Resistance Tools${NC}"
        echo ""
        echo "  1)  Back"
        echo "  2)  PasarGuard Panel (GUI)"
        echo "  3)  PasarGuard Node"
        echo "  4)  AmneziaWG 2.0 (Self-hosted)"
        echo "  5)  AmneziaVPN Client Info"
        echo ""
        echo -e "  ${CYAN}PasarGuard: https://github.com/PasarGuard${NC}"
        echo -e "  ${CYAN}AmneziaWG:   https://amnezia.org/blog/amneziawg-2-0-available-for-self-hosted${NC}"
        echo ""
        read -r -p "Select option: " choice || return 0
        case $choice in
            1) return ;;
            2)
                if confirm_install "PasarGuard Panel"; then
                    docker_check
                    print_info "Installing PasarGuard Panel..."
                    git clone https://github.com/PasarGuard/panel.git /opt/pasarguard-panel
                    (cd /opt/pasarguard-panel && docker compose up -d)
                    print_info "PasarGuard Panel installed! Docs: https://docs.pasarguard.org"
                fi
                ;;
            3)
                if confirm_install "PasarGuard Node"; then
                    print_info "Installing PasarGuard Node..."
                    bash <(curl -sL https://github.com/PasarGuard/scripts/raw/main/pg-node.sh) @ install
                fi
                ;;
            4)
                if confirm_install "AmneziaWG 2.0"; then
                    menu_amneziawg
                fi
                ;;
            5)
                print_info "AmneziaVPN Client"
                echo ""
                echo "  Download:  https://amnezia.org/downloads"
                echo "  GitHub:    https://github.com/amnezia-vpn/amnezia-client"
                echo "  Android:   https://play.google.com/store/apps/details?id=org.amnezia.vpn"
                echo "  iOS:       https://apps.apple.com/us/app/amneziavpn/id1600529900"
                echo ""
                ;;
            *) print_error "Invalid option" ;;
        esac
        echo ""
        read -r -p "Press Enter to continue..." || true
    done
}

# ─────────────────────────────────────────────────────
# Uninstaller
# ─────────────────────────────────────────────────────
_docker_stop_all() {
    local ids=()
    mapfile -t ids < <(docker ps -aq 2>/dev/null || true)
    if [[ ${#ids[@]} -gt 0 ]]; then
        docker stop "${ids[@]}" 2>/dev/null || true
        docker rm "${ids[@]}" 2>/dev/null || true
    fi
}

_uninstall_all() {
    # WireGuard
    if systemctl is-active --quiet wg-quick@wg0 2>/dev/null; then
        systemctl stop wg-quick@wg0; systemctl disable wg-quick@wg0
    fi
    apt-get remove -y wireguard wireguard-tools 2>/dev/null || true
    rm -rf /etc/wireguard

    # OpenVPN
    if systemctl is-active --quiet openvpn 2>/dev/null; then
        systemctl stop openvpn; systemctl disable openvpn
    fi
    apt-get remove -y openvpn openvpn-auth-pam 2>/dev/null || true
    rm -rf /etc/openvpn

    # OpenConnect
    docker rm -f ocserv 2>/dev/null || true
    systemctl stop ocserv 2>/dev/null || true
    apt-get remove -y ocserv 2>/dev/null || true

    # X-UI / 3X-UI
    docker rm -f x-ui 3x-ui 2>/dev/null || true
    systemctl stop x-ui 2>/dev/null || true
    rm -rf /usr/local/x-ui /etc/x-ui

    # Marzban (old example path and current official path)
    for dir in "$DOCKER_ROOT/marzban" /opt/marzban; do
        if [[ -d "$dir" ]]; then
            (cd "$dir" && docker compose down -v 2>/dev/null || true)
            rm -rf "$dir"
        fi
    done

    # SoftEther
    vpnserver stop 2>/dev/null || true
    rm -rf /usr/local/vpnserver /var/log/vpnserver

    # Hiddify
    rm -rf /opt/hiddify

    # Docker
    _docker_stop_all
    curl -fsSL https://get.docker.com | sh -s -- --purge 2>/dev/null || true
    rm -rf /var/lib/docker /var/lib/containerd /etc/docker
}

menu_uninstall() {
    while true; do
        clear_screen
        print_header
        echo -e "${BOLD}Uninstall VPN Services${NC}"
        echo ""
        echo "  1)  Back"
        echo "  2)  Remove WireGuard"
        echo "  3)  Remove OpenVPN"
        echo "  4)  Remove OpenConnect (ocserv)"
        echo "  5)  Remove X-UI / 3X-UI"
        echo "  6)  Remove Marzban"
        echo "  7)  Remove SoftEther"
        echo "  8)  Remove Hiddify"
        echo "  9)  Remove GOST"
        echo " 10)  Remove Docker"
        echo " 11)  Remove ALL (full cleanup)"
        echo ""
        read -r -p "Select option: " choice || return 0
        case $choice in
            1) return ;;
            2)
                print_info "Removing WireGuard..."
                if systemctl is-active --quiet wg-quick@wg0 2>/dev/null; then
                    systemctl stop wg-quick@wg0
                    systemctl disable wg-quick@wg0
                fi
                if grep -q wireguard-tools <<< "$(dpkg -l 2>/dev/null)"; then
                    apt-get remove -y wireguard wireguard-tools &>/dev/null || true
                fi
                rm -rf /etc/wireguard
                print_info "WireGuard removed."
                ;;
            3)
                print_info "Removing OpenVPN..."
                if systemctl is-active --quiet openvpn 2>/dev/null; then
                    systemctl stop openvpn
                    systemctl disable openvpn
                fi
                if grep -q openvpn <<< "$(dpkg -l 2>/dev/null)"; then
                    apt-get remove -y openvpn openvpn-auth-pam &>/dev/null || true
                fi
                rm -rf /etc/openvpn
                print_info "OpenVPN removed."
                ;;
            4)
                print_info "Removing OpenConnect..."
                if systemctl is-active --quiet ocserv 2>/dev/null; then
                    systemctl stop ocserv
                    systemctl disable ocserv
                fi
                if grep -q ocserv <<< "$(dpkg -l 2>/dev/null)"; then
                    apt-get remove -y ocserv &>/dev/null || true
                fi
                docker rm -f ocserv 2>/dev/null || true
                print_info "OpenConnect removed."
                ;;
            5)
                print_info "Removing X-UI / 3X-UI..."
                if systemctl is-active --quiet x-ui 2>/dev/null; then
                    systemctl stop x-ui
                    systemctl disable x-ui
                fi
                docker rm -f x-ui 3x-ui 2>/dev/null || true
                bash <(curl -Ls https://raw.githubusercontent.com/alireza0/x-ui/master/install.sh) --uninstall 2>/dev/null || true
                bash <(curl -Ls https://raw.githubusercontent.com/mhsanaei/3x-ui/master/install.sh) --uninstall 2>/dev/null || true
                rm -rf /usr/local/x-ui /etc/x-ui
                print_info "X-UI / 3X-UI removed."
                ;;
            6)
                print_info "Removing Marzban..."
                for dir in "$DOCKER_ROOT/marzban" /opt/marzban; do
                    if [[ -d "$dir" ]]; then
                        (cd "$dir" && docker compose down -v 2>/dev/null || true)
                        rm -rf "$dir"
                    fi
                done
                print_info "Marzban removed."
                ;;
            7)
                print_info "Removing SoftEther..."
                if pgrep -x vpnserver &>/dev/null; then
                    vpnserver stop
                fi
                rm -rf /usr/local/vpnserver /var/log/vpnserver
                print_info "SoftEther removed."
                ;;
            8)
                print_info "Removing Hiddify..."
                if [[ -d /opt/hiddify ]]; then
                    rm -rf /opt/hiddify
                fi
                print_info "Hiddify removed."
                ;;
            9)
                print_info "Removing GOST..."
                if command -v gost &>/dev/null; then
                    bash <(curl -fsSL "$GOST_INSTALL_URL") --uninstall 2>/dev/null || true
                fi
                print_info "GOST removed."
                ;;
            10)
                print_info "Removing Docker..."
                if command -v docker &>/dev/null; then
                    _docker_stop_all
                    curl -fsSL https://get.docker.com | sh -s -- --purge 2>/dev/null || true
                    apt-get remove -y docker docker-engine docker.io containerd runc &>/dev/null || true
                    rm -rf /var/lib/docker /var/lib/containerd /etc/docker
                fi
                print_info "Docker removed."
                ;;
            11)
                print_warn "This will remove ALL VPN services and Docker. Continue?"
                read -r -p "Type 'YES' to confirm: " confirm || return 0
                if [[ "$confirm" == "YES" ]]; then
                    _uninstall_all
                    print_info "Full cleanup complete."
                else
                    print_info "Cancelled."
                fi
                ;;
            *) print_error "Invalid option" ;;
        esac
        echo ""
        read -r -p "Press Enter to continue..." || true
    done
}

# ─────────────────────────────────────────────────────
# XanMod Kernel
# ─────────────────────────────────────────────────────
menu_xanmod() {
    while true; do
        clear_screen
        print_header
        echo -e "${BOLD}XanMod Kernel${NC}"
        echo ""
        echo "  1)  Back"
        echo "  2)  Check Secure Boot Status"
        echo "  3)  Install XanMod Kernel"
        echo ""
        read -r -p "Select option: " choice || return 0
        case $choice in
            1) return ;;
            2)
                if grep -q "SecureBoot enabled" <<< "$(mokutil --sb-state 2>/dev/null)"; then
                    print_error "Secure Boot is ENABLED"
                    echo "  Please disable Secure Boot in BIOS/UEFI before installing XanMod."
                    echo "  After disabling, reboot and run this tool again."
                else
                    print_success "Secure Boot is disabled or not present"
                    echo "  Safe to install XanMod kernel."
                fi
                ;;
            3)
                if grep -q "SecureBoot enabled" <<< "$(mokutil --sb-state 2>/dev/null)"; then
                    print_error "Cannot install: Secure Boot is ENABLED"
                    echo "  Disable Secure Boot in BIOS/UEFI first."
                    continue
                fi
                print_info "Installing XanMod kernel..."
                codename="${VERSION_CODENAME:-unknown}"
                if ! curl -fsSI "https://deb.xanmod.org/dists/$codename/Release" >/dev/null 2>&1; then
                    print_error "XanMod publishes no packages for $codename; use Ubuntu 24.04 or newer."
                    continue
                fi
                install_pkg curl gnupg ca-certificates
                install -d -m 0755 /etc/apt/keyrings
                curl -fsSL https://dl.xanmod.org/archive.key | gpg --dearmor --yes -o /etc/apt/keyrings/xanmod-archive-keyring.gpg
                echo "deb [signed-by=/etc/apt/keyrings/xanmod-archive-keyring.gpg] http://deb.xanmod.org $codename main" > /etc/apt/sources.list.d/xanmod-release.list
                apt-get update && apt-get install -y linux-xanmod-x64v3
                print_success "XanMod installed. Reboot to activate."
                read -r -p "Reboot now? [y/N]: " reboot_choice || return 0
                if [[ "$reboot_choice" =~ ^[Yy]$ ]]; then
                    reboot
                fi
                ;;
            *) print_error "Invalid option" ;;
        esac
        echo ""
        read -r -p "Press Enter to continue..." || true
    done
}

# ─────────────────────────────────────────────────────
# BBR3
# ─────────────────────────────────────────────────────
enable_bbr3() {
    print_info "Enabling BBR3..."
    apt-get update && apt-get install -y linux-headers-generic linux-generic "linux-modules-extra-$(uname -r)"
    echo "tcp_bbr" > /etc/modules-load.d/bbr.conf
    modprobe tcp_bbr
    sysctl -w net.core.default_qdisc=fq
    sysctl -w net.ipv4.tcp_congestion_control=bbr
    if ! grep -q '^net.ipv4.tcp_congestion_control' /etc/sysctl.conf; then
        printf 'net.core.default_qdisc = fq\nnet.ipv4.tcp_congestion_control = bbr\n' >> /etc/sysctl.conf
    fi
    sysctl -p
    print_success "BBR3 enabled. Reboot to apply all changes."
    read -r -p "Reboot now? [y/N]: " reboot_choice || return 0
    if [[ "$reboot_choice" =~ ^[Yy]$ ]]; then
        reboot
    fi
}

menu_bbr3() {
    while true; do
        clear_screen
        print_header
        echo -e "${BOLD}BBR3 TCP Congestion Control${NC}"
        echo ""
        echo "  1)  Back"
        echo "  2)  Current BBR Status"
        echo "  3)  Enable BBR3"
        echo ""
        read -r -p "Select option: " choice || return 0
        case $choice in
            1) return ;;
            2)
                echo "Current congestion control: $(sysctl -n net.ipv4.tcp_congestion_control)"
                echo "Available modules: $(modprobe -n -v tcp_bbr 2>&1 || echo 'not available')"
                ;;
            3)
                enable_bbr3
                ;;
            *) print_error "Invalid option" ;;
        esac
        echo ""
        read -r -p "Press Enter to continue..." || true
    done
}

# ─────────────────────────────────────────────────────
# Shared installers (used by Proxy & Tools and Server Tools)
# ─────────────────────────────────────────────────────
install_gost() {
    if command -v gost &>/dev/null; then
        print_info "GOST is already installed"
    else
        print_info "Installing GOST..."
        bash <(curl -fsSL "$GOST_INSTALL_URL") --install
    fi
}

install_cfwarp() {
    print_info "Installing CFWarp..."
    wget -q -O "$TMP_ROOT/CFwarp.sh" "$CFWARP_INSTALL_URL" && bash "$TMP_ROOT/CFwarp.sh" <<< $'1\n1\n3'
}

install_warp_proxy() {
    print_info "Installing WARP Proxy..."
    bash <(curl -fsSL "$WARP_PROXY_INSTALL_URL")
}

install_mtproxymax() {
    print_info "Installing MTProxyMax..."
    bash <(curl -fsSL "$MTPROXYMAX_INSTALL_URL")
}

# ─────────────────────────────────────────────────────
# Proxy & Tools Menu
# ─────────────────────────────────────────────────────
menu_proxy_tools() {
    while true; do
        clear_screen
        print_header
        echo -e "${BOLD}Proxy & Tools${NC}"
        echo ""
        echo "  1)  Back"
        echo "  2)  Telegram MTProxy [Docker]"
        echo "  3)  SOCKS5/HTTP Proxy [Docker]"
        echo "  4)  Install GOST"
        echo "  5)  Install CFWarp"
        echo "  6)  Install WARP Proxy (port 4000)"
        echo "  7)  MTProxyMax (Telegram MTProto proxy)"
        echo ""
        read -r -p "Select option: " choice || return 0
        case $choice in
            1) return ;;
            2)
                if confirm_install "Telegram MTProxy"; then
                    docker_check
                    print_info "Installing Telegram MTProxy..."

                    read -r -p "Install path [$DOCKER_ROOT/mtproxy]: " mtproxy_path || return 0
                    mtproxy_path="${mtproxy_path:-$DOCKER_ROOT/mtproxy}"
                    mkdir -p "$mtproxy_path"
                    git clone https://github.com/iShift/docker-compose-mtproxy.git "$mtproxy_path"

                    read -r -p "Port [443]: " mtproxy_port || return 0
                    mtproxy_port="${mtproxy_port:-443}"
                    valid_port "$mtproxy_port" || { print_error "Port must be between 1 and 65535"; continue; }

                    read -r -p "Tag (empty=random): " mtproxy_tag || return 0
                    mtproxy_tag="${mtproxy_tag:-$(openssl rand -hex 16)}"
                    read -r -p "Secret (empty=random): " mtproxy_secret || return 0
                    mtproxy_secret="${mtproxy_secret:-$(openssl rand -hex 32)}"

                    echo "TAG=$mtproxy_tag" > "$mtproxy_path/config.env"
                    echo "SECRET=$mtproxy_secret" >> "$mtproxy_path/config.env"
                    chmod 600 "$mtproxy_path/config.env"
                    sed -i "s/443:443/$mtproxy_port:443/g" "$mtproxy_path/docker-compose.yml"

                    (cd "$mtproxy_path" && docker compose up -d)
                    print_info "MTProxy installed!"
                    echo "  Tag:    $mtproxy_tag"
                    echo "  Secret: $mtproxy_secret"
                fi
                ;;
            3)
                if confirm_install "SOCKS5/HTTP Proxy"; then
                    docker_check
                    print_info "Installing SOCKS5/HTTP Proxy..."

                    read -r -p "SOCKS port [3128]: " proxy_socks || return 0
                    proxy_socks="${proxy_socks:-3128}"
                    valid_port "$proxy_socks" || { print_error "Port must be between 1 and 65535"; return 0; }
                    read -r -p "HTTP port [1080]: " proxy_http || return 0
                    proxy_http="${proxy_http:-1080}"
                    valid_port "$proxy_http" || { print_error "Port must be between 1 and 65535"; return 0; }
                    read -r -p "Username [$PROXY_USER]: " proxy_user || return 0
                    proxy_user="${proxy_user:-$PROXY_USER}"
                    read -r -p "Password [$PROXY_PASS]: " proxy_pass || return 0
                    proxy_pass="${proxy_pass:-$PROXY_PASS}"

                    docker run --rm -d \
                        -p "$proxy_socks":3128/tcp \
                        -p "$proxy_http":1080/tcp \
                        -e PROXY_LOGIN="$proxy_user" \
                        -e PROXY_PASSWORD="$proxy_pass" \
                        -e PRIMARY_RESOLVER=2001:4860:4860::8888 \
                        --name lazy-proxy --restart unless-stopped \
                        tarampampam/3proxy:latest

                    print_info "Proxy installed!"
                    echo "  SOCKS5: $proxy_user:$proxy_pass@<your-ip>:$proxy_socks"
                    echo "  HTTP:   $proxy_user:$proxy_pass@<your-ip>:$proxy_http"
                fi
                ;;
            4) install_gost ;;
            5) install_cfwarp ;;
            6) install_warp_proxy ;;
            7)
                if confirm_install "MTProxyMax"; then
                    install_mtproxymax
                fi
                ;;
            *) print_error "Invalid option" ;;
        esac
        echo ""
        read -r -p "Press Enter to continue..." || true
    done
}

# ─────────────────────────────────────────────────────
# Server Options
# ─────────────────────────────────────────────────────
menu_server_tools() {
    while true; do
        clear_screen
        print_header
        show_system_info
        show_ip_info
        echo ""
        echo -e "${BOLD}Server Tools${NC}"
        echo ""
        echo "  1)  Back"
        echo "  2)  Ubuntu Optimizer"
        echo "  3)  Install Docker"
        echo "  4)  Install XanMod Kernel"
        echo "  5)  Enable BBR3"
        echo "  6)  Install GOST"
        echo "  7)  Install CFWarp"
        echo "  8)  Install WARP Proxy (port 4000)"
        echo "  9)  Proxy & Tools"
        echo " 10)  System Extras (Swap & DNS)"
        echo " 11)  Uninstall VPN Services"
        echo ""
        read -r -p "Select option: " choice || return 0
        case $choice in
            1) return ;;
            2)
                print_info "Running Ubuntu Optimizer..."
                bash <(curl -s https://raw.githubusercontent.com/samsesh/Ubuntu-Optimizer/main/ubuntu-optimizer.sh)
                ;;
            3)
                docker_check
                ;;
            4) menu_xanmod ;;
            5) menu_bbr3 ;;
            6) install_gost ;;
            7) install_cfwarp ;;
            8) install_warp_proxy ;;
            9) menu_proxy_tools ;;
            10) menu_system_extras ;;
            11) menu_uninstall ;;
            *) print_error "Invalid option" ;;
        esac
        echo ""
        read -r -p "Press Enter to continue..." || true
    done
}

# ─────────────────────────────────────────────────────
# VPN Server Menu
# ─────────────────────────────────────────────────────
menu_vpn_servers() {
    while true; do
        clear_screen
        print_header
        scan_vpn_services || true
        echo ""
        echo -e "${BOLD}VPN Servers${NC}"
        echo ""
        echo "  1)  Back"
        echo "  2)  WireGuard"
        echo "  3)  OpenVPN"
        echo "  4)  OpenConnect"
        echo "  5)  SoftEther"
        echo "  6)  Xray & Proxies"
        echo "  7)  Juicity"
        echo "  8)  X-Panel SSH"
        echo "  9)  Censorship Resistance"
        echo ""
        read -r -p "Select option: " choice || return 0
        case $choice in
            1) return ;;
            2) menu_wireguard ;;
            3) menu_openvpn ;;
            4) menu_openconnect ;;
            5)
                if confirm_install "SoftEther"; then
                    print_info "Installing SoftEther..."
                    git clone https://github.com/samsesh/softether-install.git "$TMP_ROOT/se"
                    (cd "$TMP_ROOT/se" && bash install.sh)
                fi
                ;;
            6) menu_xray ;;
            7)
                if confirm_install "Juicity"; then
                    print_info "Installing Juicity..."
                    bash <(curl -fsSL https://raw.githubusercontent.com/samsesh/Juicity-Installer/main/juicity-installer.sh)
                fi
                ;;
            8)
                if confirm_install "X-Panel SSH"; then
                    print_info "Installing X-Panel SSH..."
                    bash <(curl -fsSL https://raw.githubusercontent.com/xpanel-cp/XPanel-SSH-User-Management/master/install.sh) --ipv4
                    bash <(curl -fsSL https://raw.githubusercontent.com/xpanel-cp/XPanel-SSH-User-Management/master/block_iran.sh) --ipv4
                    bash <(curl -fsSL https://raw.githubusercontent.com/xpanel-cp/XPanel-SSH-User-Management/master/fix-call.sh) --ipv4
                fi
                ;;
            9) menu_censorship_resistance ;;
            *) print_error "Invalid option" ;;
        esac
        echo ""
        read -r -p "Press Enter to continue..." || true
    done
}

# ─────────────────────────────────────────────────────
# Service Management
# ─────────────────────────────────────────────────────
_service_kind() {
    local name="$1"
    if command -v docker &>/dev/null && grep -qx "$name" < <(docker ps -a --format '{{.Names}}' 2>/dev/null); then
        echo "docker"
    elif grep -q . < <(systemctl list-unit-files --no-legend "$name.service" 2>/dev/null); then
        echo "systemd"
    fi
}

_ask_service_name() {
    local name
    read -r -p "Service or container name: " name || return 1
    [[ -n "$name" ]] || return 1
    echo "$name"
}

list_services() {
    print_section "Systemd services"
    local unit state found=0
    local units=("wg-quick@wg0" "wireguard" "openvpn" "ocserv" "x-ui" "3x-ui" "pritunl" \
                 "softether" "hysteria" "naiveproxy" "juicity" "hiddify" "marzban" "docker")
    for unit in "${units[@]}"; do
        if grep -q . < <(systemctl list-unit-files --no-legend "$unit.service" 2>/dev/null); then
            state=$(systemctl is-active "$unit" 2>/dev/null || true)
            printf "  %-20s %s\n" "$unit" "${state:-unknown}"
            found=1
        fi
    done
    [[ $found -eq 0 ]] && echo "  No known VPN service units found."

    if command -v docker &>/dev/null; then
        print_section "Docker containers"
        local containers
        containers=$(docker ps -a --format '  {{.Names}}  {{.Status}}  ({{.Image}})' 2>/dev/null || true)
        if [[ -n "$containers" ]]; then
            echo "$containers"
        else
            echo "  No containers found."
        fi
    fi
}

service_action() {
    local action="$1" name kind
    name=$(_ask_service_name) || return 0
    kind=$(_service_kind "$name")
    case "$kind" in
        docker)  docker "$action" "$name" ;;
        systemd) systemctl "$action" "$name" ;;
        *)       print_error "No systemd service or Docker container named '$name'." ;;
    esac
}

service_status() {
    local name kind
    name=$(_ask_service_name) || return 0
    kind=$(_service_kind "$name")
    case "$kind" in
        docker)  docker ps -a --filter "name=^${name}$" --format '{{.Names}}  {{.Status}}  ({{.Image}})' ;;
        systemd) systemctl status "$name" --no-pager -l 2>&1 | head -30 ;;
        *)       print_error "No systemd service or Docker container named '$name'." ;;
    esac
}

service_logs() {
    local name kind
    name=$(_ask_service_name) || return 0
    kind=$(_service_kind "$name")
    case "$kind" in
        docker)  docker logs --tail 40 "$name" 2>&1 || true ;;
        systemd) journalctl -u "$name" -n 40 --no-pager 2>/dev/null || true ;;
        *)       print_error "No systemd service or Docker container named '$name'." ;;
    esac
}

menu_services() {
    while true; do
        clear_screen
        print_header
        echo -e "${BOLD}Manage Services${NC}"
        echo ""
        echo "  1)  Back"
        echo "  2)  List VPN services & containers"
        echo "  3)  Start service"
        echo "  4)  Stop service"
        echo "  5)  Restart service"
        echo "  6)  Show status"
        echo "  7)  Show logs (last 40 lines)"
        echo ""
        read -r -p "Select option: " choice || return 0
        case $choice in
            1) return ;;
            2) list_services ;;
            3) service_action start ;;
            4) service_action stop ;;
            5) service_action restart ;;
            6) service_status ;;
            7) service_logs ;;
            *) print_error "Invalid option" ;;
        esac
        echo ""
        read -r -p "Press Enter to continue..." || true
    done
}

# ─────────────────────────────────────────────────────
# Firewall (ufw)
# ─────────────────────────────────────────────────────
_ensure_ufw() {
    if ! command -v ufw &>/dev/null; then
        print_info "Installing ufw..."
        install_pkg ufw
    fi
    if ! command -v ufw &>/dev/null; then
        print_error "ufw is not available on this system."
        return 1
    fi
}

menu_firewall() {
    while true; do
        clear_screen
        print_header
        echo -e "${BOLD}Firewall (ufw)${NC}"
        echo ""
        echo "  1)  Back"
        echo "  2)  Show status & rules"
        echo "  3)  Allow a port"
        echo "  4)  Delete a rule"
        echo "  5)  Enable firewall"
        echo "  6)  Disable firewall"
        echo ""
        read -r -p "Select option: " choice || return 0
        case $choice in
            1) return ;;
            2)
                _ensure_ufw && ufw status numbered
                ;;
            3)
                if _ensure_ufw; then
                    read -r -p "Port (1-65535): " fw_port || continue
                    valid_port "$fw_port" || { print_error "Invalid port."; continue; }
                    read -r -p "Protocol [any/tcp/udp] (default: any): " fw_proto || continue
                    case "${fw_proto:-any}" in
                        any)     ufw allow "$fw_port" ;;
                        tcp|udp) ufw allow "$fw_port/$fw_proto" ;;
                        *)       print_error "Protocol must be any, tcp or udp." ;;
                    esac
                fi
                ;;
            4)
                if _ensure_ufw; then
                    ufw status numbered
                    read -r -p "Rule number to delete: " fw_num || continue
                    [[ "$fw_num" =~ ^[0-9]+$ ]] || { print_error "Invalid rule number."; continue; }
                    ufw delete "$fw_num"
                fi
                ;;
            5)
                if _ensure_ufw; then
                    print_warn "Enabling ufw can lock you out of SSH if port 22 is not allowed."
                    read -r -p "Allow SSH first and enable? (y/N): " fw_confirm || continue
                    if [[ "$fw_confirm" =~ ^[Yy]$ ]]; then
                        ufw allow OpenSSH 2>/dev/null || ufw allow 22/tcp
                        ufw --force enable
                    fi
                fi
                ;;
            6)
                _ensure_ufw && ufw disable
                ;;
            *) print_error "Invalid option" ;;
        esac
        echo ""
        read -r -p "Press Enter to continue..." || true
    done
}

# ─────────────────────────────────────────────────────
# Backup & Restore
# ─────────────────────────────────────────────────────
BACKUP_DIR="${BACKUP_DIR:-/root/lazy-vpn-backups}"

_backup_paths() {
    local p
    for p in /etc/wireguard /etc/openvpn /etc/ocserv /etc/x-ui /usr/local/x-ui \
             /opt/marzban /etc/amnezia /opt/hiddify /opt/pasarguard-panel "$DOCKER_ROOT"; do
        [[ -e "$p" ]] && echo "$p"
    done
}

backup_create() {
    local paths
    mapfile -t paths < <(_backup_paths)
    if [[ ${#paths[@]} -eq 0 ]]; then
        print_warn "No VPN configuration files found to back up."
        return 0
    fi
    mkdir -p "$BACKUP_DIR"
    local file
    file="$BACKUP_DIR/lazy-vpn-backup-$(date +%Y%m%d-%H%M%S).tar.gz"
    if tar czf "$file" "${paths[@]}" 2>/dev/null; then
        print_success "Backup created: $file ($(du -h "$file" | cut -f1))"
        echo "  Included: ${paths[*]}"
        echo "  Note: Docker volumes (/var/lib/docker) are not included."
    else
        rm -f "$file"
        print_error "Backup failed."
    fi
}

backup_list() {
    local files=() i=1 f
    mapfile -t files < <(find "$BACKUP_DIR" -maxdepth 1 -name 'lazy-vpn-backup-*.tar.gz' 2>/dev/null | sort)
    if [[ ${#files[@]} -eq 0 ]]; then
        print_info "No backups in $BACKUP_DIR."
        return 0
    fi
    print_section "Backups in $BACKUP_DIR"
    for f in "${files[@]}"; do
        printf "  %2d) %s (%s)\n" "$i" "$(basename "$f")" "$(du -h "$f" | cut -f1)"
        ((i++))
    done
    return 0
}

backup_restore() {
    local files=() f num
    mapfile -t files < <(find "$BACKUP_DIR" -maxdepth 1 -name 'lazy-vpn-backup-*.tar.gz' 2>/dev/null | sort)
    if [[ ${#files[@]} -eq 0 ]]; then
        print_info "No backups in $BACKUP_DIR."
        return 0
    fi
    backup_list
    echo ""
    read -r -p "Number to restore: " num || return 0
    if ! [[ "$num" =~ ^[0-9]+$ ]] || (( num < 1 || num > ${#files[@]} )); then
        print_error "Invalid number."
        return 0
    fi
    f="${files[$((num - 1))]}"
    print_warn "This will overwrite existing configuration with the contents of:"
    echo "  $f"
    read -r -p "Type 'RESTORE' to continue: " confirm || return 0
    if [[ "$confirm" == "RESTORE" ]]; then
        tar xzf "$f" -C /
        print_success "Restore finished. Restart the affected services."
    else
        print_info "Cancelled."
    fi
}

menu_backup() {
    while true; do
        clear_screen
        print_header
        echo -e "${BOLD}Backup & Restore${NC}"
        echo ""
        echo "  Backup directory: $BACKUP_DIR"
        echo ""
        echo "  1)  Back"
        echo "  2)  Create backup"
        echo "  3)  List backups"
        echo "  4)  Restore a backup"
        echo ""
        read -r -p "Select option: " choice || return 0
        case $choice in
            1) return ;;
            2) backup_create ;;
            3) backup_list ;;
            4) backup_restore ;;
            *) print_error "Invalid option" ;;
        esac
        echo ""
        read -r -p "Press Enter to continue..." || true
    done
}

# ─────────────────────────────────────────────────────
# System Extras (swap, DNS)
# ─────────────────────────────────────────────────────
swap_status() {
    print_section "Swap"
    swapon --show || true
    free -h | awk 'NR==1 || /Swap/'
}

swap_create() {
    local size
    read -r -p "Swap size in GB [2]: " size || return 0
    size="${size:-2}"
    if ! [[ "$size" =~ ^[0-9]+$ ]] || (( size < 1 || size > 64 )); then
        print_error "Size must be a number between 1 and 64."
        return 0
    fi
    if [[ -e /swapfile ]]; then
        print_warn "/swapfile already exists. Remove it first (option 4)."
        return 0
    fi
    print_info "Creating ${size}G swap file..."
    if ! fallocate -l "${size}G" /swapfile 2>/dev/null; then
        dd if=/dev/zero of=/swapfile bs=1M count=$((size * 1024)) status=none
    fi
    chmod 600 /swapfile
    mkswap /swapfile &>/dev/null
    swapon /swapfile
    grep -q '^/swapfile' /etc/fstab || echo '/swapfile none swap sw 0 0' >> /etc/fstab
    print_success "Swap enabled (${size}G)."
}

swap_remove() {
    if [[ -e /swapfile ]]; then
        swapoff /swapfile 2>/dev/null || true
        sed -i '\|^/swapfile|d' /etc/fstab
        rm -f /swapfile
        print_info "Swap file removed."
    else
        print_info "No /swapfile found."
    fi
}

dns_show() {
    print_section "Current DNS"
    if command -v resolvectl &>/dev/null; then
        resolvectl dns 2>/dev/null || true
    fi
    grep -E '^nameserver' /etc/resolv.conf 2>/dev/null || echo "  No nameserver entries."
}

dns_set() {
    local ip1="$1" ip2="$2"
    if systemctl is-active --quiet systemd-resolved 2>/dev/null; then
        mkdir -p /etc/systemd/resolved.conf.d
        printf '[Resolve]\nDNS=%s %s\nFallbackDNS=\n' "$ip1" "$ip2" > /etc/systemd/resolved.conf.d/lazy-vpn-dns.conf
        systemctl restart systemd-resolved
    else
        if [[ -L /etc/resolv.conf ]]; then
            rm -f /etc/resolv.conf
        fi
        printf 'nameserver %s\nnameserver %s\n' "$ip1" "$ip2" > /etc/resolv.conf
    fi
    print_success "DNS set to $ip1, $ip2"
}

dns_reset() {
    rm -f /etc/systemd/resolved.conf.d/lazy-vpn-dns.conf
    if systemctl is-active --quiet systemd-resolved 2>/dev/null; then
        systemctl restart systemd-resolved
        print_info "Custom DNS removed; systemd-resolved is back to its defaults."
    else
        print_warn "systemd-resolved is not running; edit /etc/resolv.conf manually if needed."
    fi
}

menu_system_extras() {
    while true; do
        clear_screen
        print_header
        echo -e "${BOLD}System Extras${NC}"
        echo ""
        echo "  1)  Back"
        echo "  2)  Show swap & DNS status"
        echo "  3)  Create swap file"
        echo "  4)  Remove swap file"
        echo "  5)  Set DNS"
        echo "  6)  Reset DNS"
        echo ""
        read -r -p "Select option: " choice || return 0
        case $choice in
            1) return ;;
            2) swap_status; dns_show ;;
            3) swap_create ;;
            4) swap_remove ;;
            5)
                echo ""
                echo "  1) Cloudflare  (1.1.1.1, 1.0.0.1)"
                echo "  2) Google      (8.8.8.8, 8.8.4.4)"
                echo "  3) Quad9       (9.9.9.9, 149.112.112.112)"
                echo "  4) Shecan      (178.22.122.100, 185.51.200.2)"
                echo "  5) Radar       (10.202.10.202, 10.202.10.102)"
                echo "  6) Custom"
                read -r -p "DNS preset: " dns_choice || continue
                case "$dns_choice" in
                    1) dns_set 1.1.1.1 1.0.0.1 ;;
                    2) dns_set 8.8.8.8 8.8.4.4 ;;
                    3) dns_set 9.9.9.9 149.112.112.112 ;;
                    4) dns_set 178.22.122.100 185.51.200.2 ;;
                    5) dns_set 10.202.10.202 10.202.10.102 ;;
                    6)
                        local d1 d2
                        read -r -p "Primary DNS: " d1 || continue
                        read -r -p "Secondary DNS (optional): " d2 || continue
                        if [[ "$d1" =~ ^[0-9a-fA-F:.]+$ ]]; then
                            dns_set "$d1" "${d2:-$d1}"
                        else
                            print_error "Invalid IP address."
                        fi
                        ;;
                    *) print_error "Invalid option" ;;
                esac
                ;;
            6) dns_reset ;;
            *) print_error "Invalid option" ;;
        esac
        echo ""
        read -r -p "Press Enter to continue..." || true
    done
}

# ─────────────────────────────────────────────────────
# Main Menu
# ─────────────────────────────────────────────────────
main_menu() {
    while true; do
        print_header
        echo -e "${BOLD}Main Menu${NC}"
        echo ""
        echo "  1)  Server Info & Tools"
        echo "  2)  Install VPN Server"
        echo "  3)  Censorship Resistance"
        echo "  4)  Manage Services"
        echo "  5)  Firewall (ufw)"
        echo "  6)  Backup & Restore"
        echo "  7)  Quit"
        echo ""
        echo -e "  ${CYAN}GitHub:${NC} https://github.com/samsesh/lazy-vpn"
        echo -e "  ${CYAN}PasarGuard:${NC} https://github.com/PasarGuard"
        echo -e "  ${CYAN}AmneziaWG 2.0:${NC} https://amnezia.org/blog/amneziawg-2-0-available-for-self-hosted"
        echo ""
        read -r -p "Select option: " choice || return 0
        # `|| true` keeps the menu alive when an installer fails under `set -e`
        case $choice in
            1) menu_server_tools || true ;;
            2) menu_vpn_servers || true ;;
            3) menu_censorship_resistance || true ;;
            4) menu_services || true ;;
            5) menu_firewall || true ;;
            6) menu_backup || true ;;
            7) clear; exit 0 ;;
            *) print_error "Invalid option" ;;
        esac
    done
}

# ─────────────────────────────────────────────────────
# Entry Point
# ─────────────────────────────────────────────────────
usage() {
    cat <<EOF
Lazy VPN - one-script VPN server setup for Ubuntu

Usage: sudo bash lazy.sh [--help]

Environment overrides:
  DOCKER_ROOT  Docker install directory        (default: /docker)
  TMP_ROOT     Temporary download directory    (default: /tmp/lazy)
  PROXY_USER   SOCKS5/HTTP proxy username      (default: lazyvpn)
  PROXY_PASS   SOCKS5/HTTP proxy password      (default: lazyvpn)
  BACKUP_DIR   Backup & restore directory      (default: /root/lazy-vpn-backups)

Docs: https://github.com/samsesh/lazy-vpn
EOF
}

case "${1:-}" in
    -h|--help) usage; exit 0 ;;
esac

check_root
check_os
check_dependencies
main_menu
