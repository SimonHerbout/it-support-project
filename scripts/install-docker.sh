#!/usr/bin/env bash
# ---------------------------------------------------------------------------
# Install Docker Engine + Docker Compose v2 on common Linux distributions.
#
#   ./scripts/install-docker.sh
#   ./scripts/install-docker.sh --dry-run
#
# Supported package managers:
#   apt-get  Debian / Ubuntu / Raspberry Pi OS and derivatives
#   dnf/yum  Fedora / RHEL / CentOS / Rocky Linux / AlmaLinux
#   pacman   Arch Linux / Manjaro / EndeavourOS
#   zypper   openSUSE / SLES
#   apk      Alpine Linux (install bash first: sudo apk add bash)
# ---------------------------------------------------------------------------
set -euo pipefail

DRY_RUN=0
NEED_RELOGIN=0
OS_RELEASE_FILE="${OS_RELEASE_FILE:-/etc/os-release}"

usage() {
  cat <<'EOF'
Gebruik: ./scripts/install-docker.sh [--dry-run]

Installeert Docker Engine, de Docker Compose-plugin en de basispakketten
(git, curl, openssl, iproute2) met de pakketbeheerder van je distributie.
Het script start de Docker-daemon en voegt je gebruiker toe aan de docker-groep.

Ondersteund:
  apt-get  Debian, Ubuntu, Raspberry Pi OS en afgeleiden
  dnf/yum  Fedora, RHEL, CentOS, Rocky Linux, AlmaLinux
  pacman   Arch Linux, Manjaro, EndeavourOS
  zypper   openSUSE, SLES
  apk      Alpine Linux (installeer eerst bash: sudo apk add bash)

Opties:
  -n, --dry-run   Toon de commando's zonder iets te installeren of te wijzigen.
  -h, --help      Toon deze hulp.
EOF
}

info() { printf '[info] %s\n' "$*"; }
warn() { printf '[warn] %s\n' "$*" >&2; }
die()  { printf '[error] %s\n' "$*" >&2; exit 1; }

while [[ $# -gt 0 ]]; do
  case "$1" in
    -n|--dry-run) DRY_RUN=1 ;;
    -h|--help) usage; exit 0 ;;
    *) die "Onbekende optie: $1 (gebruik --help)" ;;
  esac
  shift
done

if [[ "${EUID}" -eq 0 ]]; then
  SUDO=()
elif command -v sudo >/dev/null 2>&1; then
  SUDO=(sudo)
elif [[ "$DRY_RUN" -eq 1 ]]; then
  SUDO=(sudo)
else
  die "Voer dit script uit als root of installeer sudo."
fi

if [[ "$DRY_RUN" -eq 1 ]]; then
  info "Dry-run: er wordt niets geïnstalleerd of gewijzigd."
fi

run() {
  if [[ "$DRY_RUN" -eq 1 ]]; then
    printf '[dry-run]'
    printf ' %q' "$@"
    printf '\n'
  else
    printf '+'
    printf ' %q' "$@"
    printf '\n'
    "$@"
  fi
}

install_url() {
  local url="$1" dest="$2" mode="${3:-0644}" tmp
  if [[ "$DRY_RUN" -eq 1 ]]; then
    printf '[dry-run] download %s -> %s (mode %s)\n' "$url" "$dest" "$mode"
    return 0
  fi
  tmp="$(mktemp)"
  if ! curl -fsSL "$url" -o "$tmp"; then
    rm -f "$tmp"
    die "Kon $url niet downloaden."
  fi
  if ! run "${SUDO[@]}" install -m "$mode" "$tmp" "$dest"; then
    rm -f "$tmp"
    return 1
  fi
  rm -f "$tmp"
}

write_root_file() {
  local content="$1" dest="$2"
  if [[ "$DRY_RUN" -eq 1 ]]; then
    printf '[dry-run] schrijf %s:\n%s\n' "$dest" "$content"
  else
    printf '%s\n' "$content" | "${SUDO[@]}" tee "$dest" >/dev/null
  fi
}

detect_system() {
  OS_ID="unknown"
  OS_LIKE=""
  OS_NAME="unknown"
  OS_CODENAME=""
  UBUNTU_CODENAME=""

  if [[ -r "$OS_RELEASE_FILE" ]]; then
    # shellcheck disable=SC1090
    . "$OS_RELEASE_FILE"
    OS_ID="${ID:-unknown}"
    OS_LIKE="${ID_LIKE:-}"
    OS_NAME="${PRETTY_NAME:-$OS_ID}"
    OS_CODENAME="${VERSION_CODENAME:-}"
    UBUNTU_CODENAME="${UBUNTU_CODENAME:-}"
  fi

  if command -v apt-get >/dev/null 2>&1; then
    PM="apt"
  elif command -v dnf >/dev/null 2>&1; then
    PM="dnf"
  elif command -v yum >/dev/null 2>&1; then
    PM="yum"
  elif command -v pacman >/dev/null 2>&1; then
    PM="pacman"
  elif command -v zypper >/dev/null 2>&1; then
    PM="zypper"
  elif command -v apk >/dev/null 2>&1; then
    PM="apk"
  else
    PM="unknown"
  fi
}

install_apt_distro_packages() {
  local engine_pkg="docker.io"
  if command -v docker >/dev/null 2>&1; then
    engine_pkg=""
  fi

  if [[ "$DRY_RUN" -eq 1 ]]; then
    run "${SUDO[@]}" apt-get install -y ${engine_pkg} docker-compose-v2
    return 0
  fi
  if apt-cache show docker-compose-v2 >/dev/null 2>&1; then
    run "${SUDO[@]}" apt-get install -y ${engine_pkg} docker-compose-v2
  elif apt-cache show docker-compose-plugin >/dev/null 2>&1; then
    run "${SUDO[@]}" apt-get install -y ${engine_pkg} docker-compose-plugin
  elif apt-cache show docker-compose >/dev/null 2>&1; then
    run "${SUDO[@]}" apt-get install -y ${engine_pkg} docker-compose
  else
    if [[ -n "$engine_pkg" ]]; then
      run "${SUDO[@]}" apt-get install -y "$engine_pkg"
    fi
    warn "Geen Compose-pakket gevonden; installeer de Docker Compose-plugin handmatig."
  fi
}

install_apt() {
  info "Pakketbeheerder: apt-get (${OS_NAME})"
  run "${SUDO[@]}" apt-get update
  run "${SUDO[@]}" apt-get install -y ca-certificates curl gnupg git openssl iproute2

  local repo_id="" codename=""
  case "$OS_ID" in
    debian|ubuntu|raspbian)
      repo_id="$OS_ID"
      codename="$OS_CODENAME"
      ;;
    *)
      if [[ " $OS_LIKE " == *" ubuntu "* && -n "$UBUNTU_CODENAME" ]]; then
        repo_id="ubuntu"
        codename="$UBUNTU_CODENAME"
      fi
      ;;
  esac

  if [[ -n "$repo_id" && -n "$codename" ]]; then
    info "Officiële Docker-repository voor ${repo_id} (${codename})."
    local arch
    arch="$(dpkg --print-architecture 2>/dev/null || true)"
    if [[ -z "$arch" ]]; then
      case "$(uname -m)" in
        x86_64|amd64) arch="amd64" ;;
        aarch64|arm64) arch="arm64" ;;
        armv7l) arch="armhf" ;;
        *) arch="$(uname -m)" ;;
      esac
    fi
    run "${SUDO[@]}" install -m 0755 -d /etc/apt/keyrings
    install_url "https://download.docker.com/linux/${repo_id}/gpg" /etc/apt/keyrings/docker.asc 0644
    write_root_file "deb [arch=${arch} signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/${repo_id} ${codename} stable" /etc/apt/sources.list.d/docker.list
    run "${SUDO[@]}" apt-get update
    if command -v docker >/dev/null 2>&1; then
      run "${SUDO[@]}" apt-get install -y docker-compose-plugin
    else
      run "${SUDO[@]}" apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
    fi
  else
    warn "Geen officiële Docker-repository voor deze distributie; val terug op distributiepakketten."
    install_apt_distro_packages
  fi
}

install_rpm() {
  local pm="$1" repo_id=""
  info "Pakketbeheerder: ${pm} (${OS_NAME})"
  run "${SUDO[@]}" "$pm" install -y ca-certificates curl git openssl iproute

  if [[ "$OS_ID" == "fedora" ]]; then
    repo_id="fedora"
  elif [[ "$OS_ID" =~ ^(rhel|centos|rocky|almalinux|ol)$ ]]; then
    repo_id="centos"
  elif [[ " $OS_LIKE " == *" rhel "* || " $OS_LIKE " == *" centos "* ]]; then
    repo_id="centos"
  elif [[ " $OS_LIKE " == *" fedora "* ]]; then
    repo_id="fedora"
  fi

  [[ -n "$repo_id" ]] || die "Geen officiële Docker-repository voor ${OS_NAME}. Installeer Docker handmatig."

  info "Officiële Docker-repository voor ${repo_id}."
  install_url "https://download.docker.com/linux/${repo_id}/docker-ce.repo" /etc/yum.repos.d/docker-ce.repo 0644
  run "${SUDO[@]}" "$pm" makecache
  if command -v docker >/dev/null 2>&1; then
    run "${SUDO[@]}" "$pm" install -y docker-compose-plugin
  else
    run "${SUDO[@]}" "$pm" install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
  fi
}

install_pacman() {
  info "Pakketbeheerder: pacman (${OS_NAME})"
  run "${SUDO[@]}" pacman -Syu --noconfirm
  run "${SUDO[@]}" pacman -S --needed --noconfirm \
    docker docker-compose git curl openssl iproute2 ca-certificates
}

install_zypper() {
  info "Pakketbeheerder: zypper (${OS_NAME})"
  run "${SUDO[@]}" zypper --non-interactive refresh
  run "${SUDO[@]}" zypper --non-interactive install \
    docker docker-compose git curl openssl iproute2 ca-certificates
}

install_apk() {
  info "Pakketbeheerder: apk (${OS_NAME})"
  run "${SUDO[@]}" apk add --no-cache \
    bash docker docker-cli-compose git curl openssl iproute2 ca-certificates
}

start_docker() {
  if command -v systemctl >/dev/null 2>&1 && [[ -d /run/systemd/system ]]; then
    run "${SUDO[@]}" systemctl enable --now docker
  elif command -v rc-update >/dev/null 2>&1 && command -v rc-service >/dev/null 2>&1; then
    run "${SUDO[@]}" rc-update add docker default
    if [[ "$DRY_RUN" -eq 1 ]]; then
      run "${SUDO[@]}" rc-service docker start
    elif ! "${SUDO[@]}" rc-service docker status >/dev/null 2>&1; then
      run "${SUDO[@]}" rc-service docker start
    fi
  elif command -v service >/dev/null 2>&1; then
    run "${SUDO[@]}" service docker start
  else
    warn "Geen systeemservice-manager gevonden; start de Docker-daemon handmatig."
  fi
}

add_docker_group() {
  local target=""
  if [[ -n "${SUDO_USER:-}" && "${SUDO_USER}" != "root" ]]; then
    target="$SUDO_USER"
  elif [[ "${EUID}" -ne 0 ]]; then
    target="$(id -un)"
  else
    return 0
  fi

  local groups
  groups="$(id -nG "$target" 2>/dev/null || true)"
  if [[ " $groups " == *" docker "* ]]; then
    return 0
  fi

  if command -v usermod >/dev/null 2>&1; then
    run "${SUDO[@]}" usermod -aG docker "$target"
    NEED_RELOGIN=1
  elif command -v addgroup >/dev/null 2>&1; then
    run "${SUDO[@]}" addgroup "$target" docker
    NEED_RELOGIN=1
  else
    warn "Voeg '${target}' handmatig toe aan de docker-groep."
  fi
}

have_prerequisites() {
  local cmd
  for cmd in docker git curl openssl ip; do
    command -v "$cmd" >/dev/null 2>&1 || return 1
  done
  docker compose version >/dev/null 2>&1
}

verify_install() {
  if [[ "$DRY_RUN" -eq 1 ]]; then
    run docker --version
    run docker compose version
    return 0
  fi
  command -v docker >/dev/null 2>&1 || die "Docker werd niet gevonden na de installatie."
  info "$(docker --version)"
  if ! docker compose version >/dev/null 2>&1; then
    die "Docker Compose v2 is niet beschikbaar. Controleer de installatie van de Compose-plugin."
  fi
  info "$(docker compose version)"
  if "${SUDO[@]}" docker info >/dev/null 2>&1; then
    info "Docker-daemon is bereikbaar."
  else
    warn "Docker-daemon is nog niet bereikbaar. Controleer de service of log opnieuw in."
  fi
}

# ---------------------------------------------------------------------------
# Main
# ---------------------------------------------------------------------------
detect_system
info "Gedetecteerd: ${OS_NAME} (pakketbeheerder: ${PM})"
[[ "$PM" != "unknown" ]] || die "Geen ondersteunde pakketbeheerder gevonden (apt, dnf, yum, pacman, zypper of apk)."

if have_prerequisites; then
  info "Docker, Docker Compose en de basispakketten zijn al geïnstalleerd."
else
  case "$PM" in
    apt) install_apt ;;
    dnf|yum) install_rpm "$PM" ;;
    pacman) install_pacman ;;
    zypper) install_zypper ;;
    apk) install_apk ;;
  esac
fi

start_docker
add_docker_group
verify_install

if [[ "$DRY_RUN" -eq 1 ]]; then
  info "Dry-run voltooid; er is niets gewijzigd."
else
  info "Klaar."
  if [[ "$NEED_RELOGIN" -eq 1 ]]; then
    cat <<'EOF'

Voer dit uit om de nieuwe docker-groep te activeren:
  newgrp docker
of log uit en opnieuw in. Start daarna de stack:
  ./scripts/setup.sh
EOF
  else
    cat <<'EOF'

Start nu de stack:
  ./scripts/setup.sh
EOF
  fi
fi
