#!/bin/bash
# Refactored "Fedora Things To Do!" Post-Install Script: 

# ==============================
# 🚨 Root Privilege Check
# ==============================
if [ "$EUID" -ne 0 ]; then
    echo "Please run this script with sudo"
    exit 1
fi

# ==============================
# 🔧 Variables
# ==============================
ACTUAL_USER="$SUDO_USER"
ACTUAL_HOME=$(eval echo "~$ACTUAL_USER")
LOG_FILE="/var/log/fedora_setup.log"
ZSHRC="$ACTUAL_HOME/.zshrc"
BASHRC="$ACTUAL_HOME/.bashrc"
FISH_CONF="$ACTUAL_HOME/.config/fish/config.fish"

# ==============================
# 🎨 Colored Echo
# ==============================
color_echo() {
    local color="$1"
    local text="$2"
    case "$color" in
        red) echo -e "\033[0;31m$text\033[0m" ;;
        green) echo -e "\033[0;32m$text\033[0m" ;;
        yellow) echo -e "\033[1;33m$text\033[0m" ;;
        blue) echo -e "\033[0;34m$text\033[0m" ;;
        *) echo "$text" ;;
    esac
}

# ==============================
# 🧾 Logging & Errors
# ==============================
log_message() {
    echo "$(date '+%Y-%m-%d %H:%M:%S') - $1" | tee -a "$LOG_FILE"
}

trap 'color_echo "red" "An unexpected error occurred. Exiting."; exit 1' ERR

# ==============================
# 💾 Backup Utility
# ==============================
backup_file() {
    local file="$1"
    if [ -f "$file" ]; then
        cp "$file" "$file.bak"
        color_echo "green" "Backed up: $file"
    fi
}

# Replaces a file safely (removes it first if it exists)
replace_file() {
    local file="$1"
    if [ -f "$file" ]; then
        rm -f "$file"
        color_echo "yellow" "Existing file $file removed"
    fi
    touch "$file"
    color_echo "green" "Created new file $file"
}

append_if_missing() {
    local line="$1"
    local file="$2"
    if [ ! -f "$file" ]; then
        touch "$file"
        color_echo "yellow" "$file did not exist. Created new file."
    fi
    if ! grep -Fxq "$line" "$file"; then
        echo "$line" >> "$file"
        color_echo "green" "Added '$line' to $file"
    else
        color_echo "yellow" "'$line' already exists in $file"
    fi
}
# ==============================
# 📦 Install Helpers
# ==============================
dnf_install() {
    dnf install -y "$@" || { color_echo "red" "DNF install failed: $*"; exit 1; }
}

flatpak_install() {
    local package="$1"
    color_echo "yellow" "Installing $package via Flatpak..."
    flatpak install -y flathub "$package" || { color_echo "red" "Flatpak install failed: $package"; exit 1; }
    color_echo "green" "$package installed successfully."
}

# ==============================
# 🔄 System Setup
# ==============================
system_setup() {
    color_echo "blue" "Upgrading system..."
    sudo dnf config-manager --save --setopt='*'.skip_if_unavailable=true
    sudo dnf clean all
    sudo dnf --refresh update
    dnf upgrade -y

    color_echo "yellow" "Configuring DNF..."
    backup_file "/etc/dnf/dnf.conf"
    append_if_missing 'max_parallel_downloads=10' '/etc/dnf/dnf.conf'
    append_if_missing 'fastestmirror=True' '/etc/dnf/dnf.conf'
    
    dnf_install dnf-plugins-core dnf-automatic

    sed -i 's/apply_updates = no/apply_updates = yes/' /etc/dnf/automatic.conf
    systemctl enable --now dnf-automatic.timer

    color_echo "yellow" "Checking for firmware updates..."
    fwupdmgr refresh --force
    fwupdmgr get-updates
    fwupdmgr update -y

    color_echo "yellow" "Enabling RPM Fusion..."
    dnf_install https://download1.rpmfusion.org/free/fedora/rpmfusion-free-release-$(rpm -E %fedora).noarch.rpm
    dnf_install https://download1.rpmfusion.org/nonfree/fedora/rpmfusion-nonfree-release-$(rpm -E %fedora).noarch.rpm
    dnf update @core -y
    
    color_echo "yellow" "Updating settings..."
    rm /etc/xdg/autostart/org.gnome.Software.desktop
    systemctl disable NetworkManager-wait-online.service
    rm -f /usr/lib64/firefox/browser/defaults/preferences/firefox-redhat-default-prefs.js
}

# ==============================
# 🧩 App Installations
# ==============================
install_apps() {
    color_echo "yellow" "Installing essential tools..."
    dnf_install htop tmux fastfetch unzip unrar git wget curl gnome-tweaks waydroid wireshark distrobox fuse neovim bat
    
    flatpak_install com.mattjakeman.ExtensionManager
    flatpak_install com.github.tchx84.Flatseal
    flatpak_install io.missioncenter.MissionCenter
    flatpak_install fr.handbrake.ghb
    flatpak_install org.videolan.VLC


    color_echo "yellow" "Installing browsers..."
    flatpak_install com.brave.Browser
    flatpak_install app.zen_browser.zen

    color_echo "yellow" "Installing messaging tools..."
    flatpak_install org.telegram.desktop

    color_echo "yellow" "Installing productivity tools..."
    flatpak_install io.github.kolunmi.Bazaar
    flatpak_install md.obsidian.Obsidian
    flatpak_install com.bitwarden.desktop

    color_echo "yellow" "Installing development tools..."
    dnf_install podman podman-compose podman-docker pipx golang groovy java-devel nodejs yarnpkg
    mkdir "$ACTUAL_HOME/.npm-global"
    npm config set prefix '$ACTUAL_HOME/.npm-global'
    append_if_missing "export PATH=~/.npm-global/bin:$PATH" "$ACTUAL_HOME/.profile"
    source "$ACTUAL_HOME/.profile"
    npm install -g bun 
    flatpak_install io.podman_desktop.PodmanDesktop
    flatpak_install com.ranfdev.DistroShelf
    flatpak_install io.github.flattool.Warehouse
    flatpak_install it.mijorus.gearlever
}

gnome_settings(){    
    sudo firewall-cmd --permanent --zone=public --add-service=kdeconnect
    gsettings set org.gnome.desktop.interface show-battery-percentage true
    gsettings set org.gnome.desktop.interface enable-animations false
    gsettings set org.gnome.desktop.input-sources xkb-options "['caps:swapescape']"
    gsettings set org.gnome.mutter center-new-windows true
    gsettings set org.gnome.desktop.interface enable-hot-corners false
    gsettings set org.gnome.desktop.interface enable-animations false
    gsettings set org.gnome.desktop.session idle-delay 600 # idle delay 10 mins
    gsettings set org.gnome.mutter center-new-windows true
    gsettings set org.gnome.desktop.wm.preferences button-layout ':minimize,maximize,close'
}

# ==============================
# 🧠 Zsh, Starship, Plugins
# ==============================
setup_zsh() {
   color_echo "yellow" "Installing Zsh and configuring for user: $ACTUAL_USER"
   dnf_install -y zsh fish
   sudo -u "$ACTUAL_USER" sh -c "RUNZSH=no CHSH=no $(curl -fsSL https://raw.github.com/ohmyzsh/ohmyzsh/master/tools/install.sh)" --unattended
   # chsh -s "/usr/bin" "$ACTUAL_USER"

   # Plugin directories
   ZSH_PLUGINS="${ACTUAL_HOME}/.oh-my-zsh/custom/plugins"
   # Clone Zsh plugins (as actual user, into their own home)
   sudo -u "$ACTUAL_USER" git clone https://github.com/zsh-users/zsh-autosuggestions "${ZSH_PLUGINS}/zsh-autosuggestions"
   sudo -u "$ACTUAL_USER" git clone https://github.com/marlonrichert/zsh-autocomplete.git "${ZSH_PLUGINS}/zsh-autocomplete"
   sudo -u "$ACTUAL_USER" git clone https://github.com/zsh-users/zsh-syntax-highlighting.git "${ZSH_PLUGINS}/zsh-syntax-highlighting"
   
   # Update .zshrc plugin list (replace or patch plugins line)
   sed -i 's/^plugins=.*/plugins=(dnf aliases git zsh-autosuggestions zsh-autocomplete z zsh-syntax-highlighting)/' "$ZSHRC"
   
   color_echo "green" "Zsh, Oh My Zsh and plugins configured successfully."
}

setup_cli() {
    color_echo "yellow" "Installing CLI tools and Homebrew..."
    
    sudo -u "$ACTUAL_USER" git clone "https://github.com/snh1999/lazyvim" "$ACTUAL_HOME/.config/nvim"
    
    dnf_install procps-ng curl file 
    
    # Install Homebrew if not installed
    if [ ! -d "/home/linuxbrew/.linuxbrew" ]; then
        sudo -u "$ACTUAL_USER" /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)" || {
            color_echo "red" "Homebrew installation failed. Exiting."
            exit 1
        }
        color_echo "green" "Homebrew installed successfully."
    else
        color_echo "yellow" "Homebrew already installed."
    fi
    
    # Setup shell environment
    append_if_missing 'eval "$(/home/linuxbrew/.linuxbrew/bin/brew shellenv)"' "$ZSHRC"
    append_if_missing 'eval "$(/home/linuxbrew/.linuxbrew/bin/brew shellenv)"' "$BASHRC"
    append_if_missing 'eval "$(/home/linuxbrew/.linuxbrew/bin/brew shellenv)"' "$FISH_CONF"

    
    # Run brew commands as actual user
    sudo -u "$ACTUAL_USER" bash -c '
        eval "$(/home/linuxbrew/.linuxbrew/bin/brew shellenv)"
        brew update --force
        brew install fd ripgrep zoxide
        brew install fzf
        "$(brew --prefix)/opt/fzf/install" --all
        brew install atuin
        brew install starship
        brew install carapace
    '
   sudo -u "$ACTUAL_USER" sh -c "$(curl -fsSL https://starship.rs/install.sh)" -- -y
   sudo -u "$ACTUAL_USER" curl -o- https://raw.githubusercontent.com/nvm-sh/nvm/v0.40.3/install.sh | bash
   
    append_if_missing 'eval "$(starship init zsh)"' "$ZSHRC"
    append_if_missing 'eval "$(starship init bash)"' "BASHRC"
    append_if_missing 'starship init fish | source' "$FISH_CONF"
    
    # Setup zoxide and atuin in user rc files
    append_if_missing 'eval "$(zoxide init zsh)"' "$ZSHRC"
    append_if_missing 'eval "$(atuin init bash)"' "$BASHRC"
    append_if_missing 'atuin init fish | source' "$FISH_CONF"
    
# Carapace completions setup
if ! grep -q 'carapace _carapace' "$ZSHRC"; then
    cat <<'EOF' >> "$ZSHRC"

# Carapace completions
export CARAPACE_BRIDGES="zsh,fish,bash,inshellisense"
zstyle ':completion:*' format $'\e[2;37mCompleting %d\e[m'
source <(carapace _carapace)
EOF
        color_echo "green" "Carapace setup added to .zshrc"
    else
        color_echo "yellow" "Carapace already configured in .zshrc"
    fi
# Carapace completions setup bash
if ! grep -q 'carapace _carapace' "$BASHRC"; then
    cat <<'EOF' >> "$BASHRC"

# Carapace completions bash
export CARAPACE_BRIDGES='zsh,fish,bash,inshellisense' 
source <(carapace _carapace)
EOF
        color_echo "green" "Carapace setup added to .bashrc"
    else
        color_echo "yellow" "Carapace already configured in .bashrc"
    fi
# Carapace completions setup fish
if ! grep -q 'carapace _carapace' "$FISH_CONF"; then
    cat <<'EOF' >> "$FISH_CONF"

# Carapace completions
set -Ux CARAPACE_BRIDGES 'zsh,fish,bash,inshellisense' # optional
carapace _carapace | source
EOF
        color_echo "green" "Carapace setup added to fish config"
    else
        color_echo "yellow" "Carapace already configured in fish config"
    fi

    color_echo "green" "CLI tools and Homebrew environment setup completed successfully."
}

# ==============================
# Multimedia
# ==============================
install_multimedia() {
    # Install multimedia codecs to enhance multimedia capabilities 
    color_echo "yellow" "Installing multimedia codecs..." 
    dnf swap ffmpeg-free ffmpeg --allowerasing -y 
    dnf group install sound-and-video -y 
    dnf update @multimedia --setopt="install_weak_deps=False" --exclude=PackageKit-gstreamer-plugin -y 
    dnf update @sound-and-video -y 
    color_echo "yellow" "Installing vaapi setup..." 
    dnf_install ffmpeg-libs libva libva-utils  
    dnf_install nvidia-vaapi-driver 
    color_echo "yellow" "Adding firefox h264 support..." 
    dnf_install openh264 gstreamer1-plugin-openh264 mozilla-openh264 
    dnf config-manager setopt fedora-cisco-openh264.enabled=1 
    color_echo "yellow" "Installing AMD Hardware Accelerated Codecs..." 
    dnf_install mesa-dri-drivers mesa-vulkan-drivers vulkan-loader mesa-libGLU -y
    dnf swap mesa-va-drivers mesa-va-drivers-freeworld -y 
    dnf swap mesa-vdpau-drivers mesa-vdpau-drivers-freeworld -y 
    dnf swap mesa-va-drivers.i686 mesa-va-drivers-freeworld.i686 -y 
    dnf swap mesa-vdpau-drivers.i686 mesa-vdpau-drivers-freeworld.i686 -y 
}

# ==============================
# 🔡 Fonts & Themes
# ==============================
install_fonts() {
    color_echo "yellow" "Installing Microsoft Core Fonts..."
    dnf_install curl cabextract xorg-x11-font-utils fontconfig
    rpm -i https://downloads.sourceforge.net/project/mscorefonts2/rpms/msttcore-fonts-installer-2.6-1.noarch.rpm

    color_echo "yellow" "Installing Google Fonts..."
    wget -O /tmp/google-fonts.zip https://github.com/google/fonts/archive/main.zip
    mkdir -p "$ACTUAL_HOME/.local/share/fonts/google"
    unzip -q /tmp/google-fonts.zip -d "$ACTUAL_HOME/.local/share/fonts/google"
    fc-cache -fv
    rm -f /tmp/google-fonts.zip

    color_echo "yellow" "Installing Extra Fonts..."
    dnf copr enable peterwu/iosevka -y
    dnf update -y
    dnf_install iosevka-term-fonts jetbrains-mono-fonts-all terminus-fonts terminus-fonts-console google-noto-fonts-common fira-code-fonts cabextract xorg-x11-font-utils fontconfig papirus-icon-theme

    color_echo "yellow" "Installing Adobe Fonts..."
    mkdir -p "$ACTUAL_HOME/.local/share/fonts/adobe"
    git clone --depth 1 https://github.com/adobe-fonts/source-sans.git "$ACTUAL_HOME/.local/share/fonts/adobe/source-sans"
    git clone --depth 1 https://github.com/adobe-fonts/source-serif.git "$ACTUAL_HOME/.local/share/fonts/adobe/source-serif"
    git clone --depth 1 https://github.com/adobe-fonts/source-code-pro.git "$ACTUAL_HOME/.local/share/fonts/adobe/source-code-pro"
    fc-cache -f
}

# ==============================
# 🌐 Cloudflare Secure DNS
# ==============================
configure_dns() {
    DNS_CONF="/etc/systemd/resolved.conf.d/99-dns-over-tls.conf"
    replace_file "$DNS_CONF"
    cat <<EOF > "$DNS_CONF"
[Resolve]
DNS=1.1.1.2#security.cloudflare-dns.com 1.0.0.2#security.cloudflare-dns.com 2606:4700:4700::1112#security.cloudflare-dns.com 2606:4700:4700::1002#security.cloudflare-dns.com
DNSOverTLS=yes
EOF
   color_echo "green" "DNS over TLS config written to $DNS_CONF"
}

# ==============================
# 🧹 System Cleanup
# ==============================
cleanup_system() {
    color_echo "yellow" "Cleaning up..."
    dnf clean all
    rm -rf /var/cache/dnf
    dnf autoremove -y
    cd /tmp || cd $ACTUAL_HOME || cd /
}

# ==============================
# 🔁 Reboot Prompt
# ==============================
prompt_reboot() {
    read -p "Reboot now? [y/N]: " answer
    if [[ "$answer" =~ ^[Yy]$ ]]; then
        color_echo "green" "Rebooting..."
        reboot
    else
        color_echo "yellow" "Reboot skipped."
    fi
}

# ==============================
# 🧭 Execution Flow
# ==============================
echo ""
color_echo "blue" "╔══════════════════════════════════════╗"
color_echo "blue" "║ Fedora Workstation Setup Script 🚀   ║"
color_echo "blue" "╚══════════════════════════════════════╝"
echo ""

log_message "Script started"

#system_setup
#install_multimedia
#install_apps
#setup_zsh
setup_cli
# install_fonts
configure_dns
cleanup_system
gnome_settings

log_message "Setup complete"
color_echo "green" "All steps completed. Enjoy your Fedora Workstation!"

prompt_reboot

