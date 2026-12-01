#!/bin/bash

sudo -v

FPLATFORM=""

while [[ $# -gt 0 ]]; do
    case "$1" in
        --intel)
            FPLATFORM="intel"
            shift
            ;;
        --silicon|--arm64)
            FPLATFORM="silicon"
            shift
            ;;
        *)
            echo "Unknown option: $1"
            echo "Usage: install.sh [--intel | --silicon]"
            exit 1
            ;;
    esac
done

dtcplatform() {
    if [ -n "$FPLATFORM" ]; then
        echo "$FPLATFORM"
    elif [ "$(uname -m)" = "arm64" ]; then
        echo "silicon"
    else
        echo "intel"
    fi
}

printf "%.0s\n" {1..50}
cd ~/

BLACK="\033[0;30m"
DARK_PURPLE="\033[0;35m"
PURPLE="\033[1;35m"
PINK="\033[1;38;5;206m"
CYAN="\033[1;36m"
GREEN="\033[0;32m"
RESET="\033[0m"
BOLD="\033[1m"

noxversionapi="https://noxium.yeenrux.dev/api/macstatus.json"
robloxapi="https://clientsettingscdn.roblox.com/v2/client-version/MacPlayer"
nox="https://noxium.yeenrux.dev/builds/noxium.zip"

siliconappPath="/Applications/Roblox.app"
intelappPath="/Applications/RobloxPlayer.app"
noxdir="$HOME/Documents/Noxium"
workdir="$noxdir/Workspace"
confdir="$noxdir/Config"
tmp="/tmp"

if [ -z "$siliconappPath" ] || [ -z "$noxdir" ]; then
    echo "Error"
    exit 1
fi

step() { echo -e "${BOLD}${DARK_PURPLE}▶ $1${RESET}"; }
ok() { echo -e "${BOLD}${GREEN}✓ $1${RESET}"; }
warn() { echo -e "${BOLD}${PURPLE}! $1${RESET}"; }
err() { echo -e "${BOLD}${CYAN}✘ $1${RESET}"; }

progress_bar() {
    local total=$1
    local current=$2
    local width=40

    [ "$total" -eq 0 ] && total=1

    local percentage=$((current * 100 / total))
    local filled=$((current * width / total))
    local empty=$((width - filled))

    printf "\r${BOLD}${DARK_PURPLE}[%s%s] ${PINK}%3d%%${RESET}" \
        "$(printf "%.0s#" $(seq 1 "$filled"))" \
        "$(printf "%.0s." $(seq 1 "$empty"))" \
        "$percentage"
}

checkversions() {
    step "Checking versions..."
    terno_version=$(curl -fsSL "$noxversionapi" | grep -oE '"roblox-version-hash"[[:space:]]*:[[:space:]]*"[^"]*"' | cut -d'"' -f4)
    ro_versions=$(curl -s "$robloxapi" 2>/dev/null)
    ro_version=$(echo "$ro_versions" | grep -oE '"clientVersionUpload":"[^"]*"' | cut -d'"' -f4)

    if [ "$terno_version" == "$ro_version" ]; then
        ok "Versions match ($terno_version)"
        echo
    else
        # more clear cuz skids like to bother me with ts
        err "Noxium is currently oudated... Roblox Version: $terno_version | Latest Noxium Roblox Version: $ro_version"
        exit 1
    fi
}

installroblox() {
    step "Checking for Roblox..."

    if [ -d "/Applications/RobloxPlayer.app" ]; then
        sudo rm -rf "/Applications/RobloxPlayer.app" 2>/dev/null
    fi
    if [ -d "/Applications/Roblox.app" ]; then
        sudo rm -rf "/Applications/Roblox.app" 2>/dev/null
    fi

    ok "Completed"
    echo

    platform="$(dtcplatform)"

    if [ ! -d "$tmp" ]; then
        mkdir -p "$tmp"
    fi

    step "Downloading Roblox..."

    if [ "$platform" = "silicon" ]; then
        url="https://setup.rbxcdn.com/mac/arm64/${ro_version}-RobloxPlayer.zip"
    else
        url="https://setup.rbxcdn.com/mac/${ro_version}-RobloxPlayer.zip"
    fi

    out="$tmp/RobloxPlayer.zip"

    total=$(curl -sI "$url" | grep -i Content-Length | awk '{print $2}' | tr -d '\r')
    [ -z "$total" ] && total=1

    curl -fsSL "$url" -o "$out" >/dev/null 2>&1 &
    pid=$!

    while kill -0 "$pid" 2>/dev/null; do
        if [ -f "$out" ]; then
            current=$(stat -f%z "$out" 2>/dev/null || echo 0)
            progress_bar "$total" "$current"
        fi
        sleep 0.1
    done

    wait "$pid"
    progress_bar "$total" "$total"
    echo

    ok "Completed"

    if [ -f "$tmp/RobloxPlayer.zip" ]; then
        echo
        step "Installing Roblox..."
        unzip -o -q "$tmp/RobloxPlayer.zip" 2>/dev/null
        if [ -d "./RobloxPlayer.app" ]; then
            mv "./RobloxPlayer.app" "/Applications/Roblox.app" 2>/dev/null
        else
            err "Failed to extract Roblox"
        fi
        rm -f "$tmp/RobloxPlayer.zip"
    fi

    ok "Completed"
    echo
}

setupdirs() {
    step "Creating directories..."
    mkdir -p "$workdir" "$confdir/other" "$noxdir/External/Configs" "$noxdir/Executor/Workspace" 2>/dev/null

    platform="$(dtcplatform)"

    # this is important because i don't wanna add an annoying ass prompt on startup to noxium
    cat > "$confdir/other/config.json" << EOF
{
  "platformselection": "$platform"
}
EOF

    ok "Completed"
    echo
}

installui() {
    # this shit pissed me off for no reason (thank you @seviordev for doing this for me)
    step "Downloading Noxium..."

    if [ -e "/Applications/Noxium.app" ]; then
        sudo rm -rf "/Applications/Noxium.app" 2>/dev/null
    fi

    zip_name="./NoxiumUI.zip"

    total=$(curl -sI "$nox" | grep -i Content-Length | awk '{print $2}' | tr -d '\r')
    [ -z "$total" ] && total=1

    curl -fsSL "$nox" -o "$zip_name" >/dev/null 2>&1 &
    pid=$!

    while kill -0 "$pid" 2>/dev/null; do
        if [ -f "$zip_name" ]; then
            current=$(stat -f%z "$zip_name" 2>/dev/null || echo 0)
            progress_bar "$total" "$current"
        fi
        sleep 0.1
    done

    wait "$pid"
    progress_bar "$total" "$total"
    echo

    ok "Completed"
    echo

    step "Installing Noxium UI..."

    unzip -o -q "$zip_name" 2>/dev/null
    app_found=$(find . -maxdepth 1 -name "*.app" -type d | head -n 1)
    if [ -n "$app_found" ] && [ -d "$app_found" ]; then
        sudo mv "$app_found" "/Applications/Noxium.app" 2>/dev/null
        ok "Completed"
        echo
    else
        echo -e " ${CYAN}✘${RESET}"
        err "Failed..."
        exit 1
    fi

    if [ -n "$zip_name" ] && [ -f "$zip_name" ]; then
        rm -f "$zip_name"
    fi
}

signroblox() {
    step "Signing Roblox & Executables"

    if [ -d "/Applications/Roblox.app" ]; then
        xattr -cr "/Applications/Roblox.app" 2>/dev/null
        codesign --force --deep --sign - "/Applications/Roblox.app" 2>/dev/null
    fi

    if [ -d "/Applications/RobloxPlayer.app" ]; then
        xattr -cr "/Applications/RobloxPlayer.app" 2>/dev/null
        codesign --force --deep --sign - "/Applications/RobloxPlayer.app" 2>/dev/null
    fi

    if [ -d "/Applications/Noxium.app" ]; then
        xattr -cr "/Applications/Noxium.app" 2>/dev/null
        codesign --verify --deep --strict "/Applications/Noxium.app"
    fi

    # incase the codesigning above doesn't do shit (again, i'm lazy to review my own work)
    # curl -fsSL https://noxium.yeenrux.dev/other/injectiontempfix.sh 2>/dev/null | bash > /dev/null 2>&1 # putting this here cuz i'm lazy as shit

    ok "Completed"
    echo
}

pintodock() {
    # fixed dock pinning bs
    dockapps=$(defaults read com.apple.dock persistent-apps 2>/dev/null)

    changed=false

    if [ -d "/Applications/Roblox.app" ] && ! echo "$dockapps" | grep -q "Roblox.app"; then
        defaults write com.apple.dock persistent-apps -array-add "<dict><key>tile-data</key><dict><key>file-data</key><dict><key>_CFURLString</key><string>/Applications/Roblox.app</string><key>_CFURLStringType</key><integer>0</integer></dict></dict></dict>"
        changed=true
    fi

    if [ -d "/Applications/RobloxPlayer.app" ] && ! echo "$dockapps" | grep -q "RobloxPlayer.app"; then
        defaults write com.apple.dock persistent-apps -array-add "<dict><key>tile-data</key><dict><key>file-data</key><dict><key>_CFURLString</key><string>/Applications/RobloxPlayer.app</string><key>_CFURLStringType</key><integer>0</integer></dict></dict></dict>"
        changed=true
    fi

    if [ -d "/Applications/Noxium.app" ] && ! echo "$dockapps" | grep -q "Noxium.app"; then
        defaults write com.apple.dock persistent-apps -array-add "<dict><key>tile-data</key><dict><key>file-data</key><dict><key>_CFURLString</key><string>/Applications/Noxium.app</string><key>_CFURLStringType</key><integer>0</integer></dict></dict></dict>"
        changed=true
    fi

    if [ "$changed" = true ]; then
        killall Dock 2>/dev/null
    fi
}

# forcefully closes roblox so people stop complaining about codesigning not working and shit
sudo killall -9 Roblox 2>/dev/null
sudo killall -9 RobloxPlayer 2>/dev/null

echo -e "${BOLD}${PURPLE}▬▬▬▬▬▬▬▬▬▬▬▬▬▬▬▬▬▬▬▬▬▬▬▬▬▬▬▬▬▬▬${RESET}"
echo -e "${BOLD}${DARK_PURPLE}       NOXIUM INSTALLER           ${RESET}"
echo -e "${BOLD}${PURPLE}▬▬▬▬▬▬▬▬▬▬▬▬▬▬▬▬▬▬▬▬▬▬▬▬▬▬▬▬▬▬▬${RESET}"
echo

setupdirs
checkversions
installroblox
installui
signroblox
pintodock

echo
step "Exiting..."
ok "Completed"

echo
echo
ok "noxium.yeenrux.dev"
echo -e "${BOLD}${DARK_PURPLE}  Noxium MacOS Install Script Made By: @needrose (GITHUB)${RESET}"
echo -e "${BOLD}${DARK_PURPLE}  Noxium MacOS Made By: @falrux (GITHUB) & @seviordev (GITHUB)${RESET}"
