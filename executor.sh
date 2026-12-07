#!/usr/bin/env bash
set -euo pipefail
umask 077

repo=Liandersson/bitchord-backup
tag=backup-2026-12-07
version=1.10.1-ptbr
asset=BitChord-1.10.1-ptbr-2026-12-07.tar.zst.gpg
checksums=SHA256SUMS.txt
app_relative=bitchord-linux/$version
profile_relative=@bitchord/desktop
launcher_name=in.bitchord.desktop.desktop
data_dir=${XDG_DATA_HOME:-$HOME/.local/share}
config_dir=${XDG_CONFIG_HOME:-$HOME/.config}
state_dir=${XDG_STATE_HOME:-$HOME/.local/state}/bitchord-backup
cache_dir=${XDG_CACHE_HOME:-$HOME/.cache}/bitchord-backup
key=$state_dir/recovery.key

fail() {
  printf 'BitChord: %s\n' "$*" >&2
  exit 1
}

case "${1:-}" in
  -h|--help)
    printf '%s\n' 'Uso: ./executor.sh [--key /caminho/recovery.key]' \
      'Baixa a cópia privada do GitHub e restaura o BitChord na sua conta.' \
      "Chave padrão: $key"
    exit 0
    ;;
  --key)
    [[ $# == 2 && -n "$2" ]] || fail 'Informe o caminho do arquivo depois de --key.'
    key=$2
    ;;
  '') [[ $# == 0 ]] || fail 'Use --help para ver as opções.' ;;
  *) fail 'Use --help para ver as opções.' ;;
esac

[[ "$(uname -s)" == Linux && "$(uname -m)" == x86_64 ]] ||
  fail 'Esta cópia contém o BitChord para Linux x86-64.'
[[ "$EUID" != 0 ]] || fail 'Execute com seu usuário, sem sudo.'
getconf GNU_LIBC_VERSION >/dev/null 2>&1 ||
  fail 'O BitChord desta cópia precisa de glibc.'
for command in gh gpg gpgconf zstd tar sha256sum flock pgrep ldd; do
  command -v "$command" >/dev/null ||
    fail "Falta o comando $command. Veja os pré-requisitos no README do GitHub."
done
[[ -f "$key" && -r "$key" && -s "$key" ]] ||
  fail "Chave de recuperação ausente. Use --key /caminho/recovery.key ou coloque-a em $state_dir/recovery.key."
for path in "$data_dir" "$config_dir" "$cache_dir"; do
  [[ "$path" == /* && "$path" != *[[:cntrl:]]* ]] ||
    fail 'Os diretórios XDG devem ser absolutos e livres de caracteres de controle.'
done

require_closed() {
  if pgrep -u "$EUID" -ix 'bitchord|bit-chord' >/dev/null; then
    fail 'Feche o BitChord, inclusive na bandeja, e execute o instalador novamente.'
  fi
}
require_closed

mkdir -p -- "$config_dir" "$cache_dir"
exec {lock_fd}>>"$config_dir/.bitchord-restore.lock"
flock -n "$lock_fd" || fail 'Outra restauração do BitChord já está em andamento.'

if ! gh auth status --hostname github.com >/dev/null 2>&1; then
  [[ -t 0 && -t 1 ]] ||
    fail 'Entre no GitHub com gh auth login ou configure GH_TOKEN com acesso ao repositório privado.'
  gh auth login --hostname github.com --web --git-protocol https ||
    fail 'O login no GitHub falhou.'
fi

scratch=$(mktemp -d "$cache_dir/restore.XXXXXXXX")
stages=()
destinations=()
previous=()
committing=false

exists() { [[ -e "$1" || -L "$1" ]]; }

cleanup() {
  local status=$? index failed=false folder
  trap - EXIT
  trap '' INT TERM HUP
  set +e
  if [[ "$committing" == true ]]; then
    for ((index=${#stages[@]} - 1; index >= 0; index--)); do
      if ! exists "${stages[index]}/new" && exists "${destinations[index]}"; then
        mv -T -- "${destinations[index]}" "${stages[index]}/new" || failed=true
      fi
      if exists "${previous[index]}" && ! exists "${destinations[index]}"; then
        mv -T -- "${previous[index]}" "${destinations[index]}" || failed=true
      fi
    done
  fi
  gpgconf --homedir "$scratch/gpg" --kill gpg-agent >/dev/null 2>&1
  if [[ "$failed" == false ]]; then
    for folder in "${stages[@]}" "$scratch"; do
      find "$folder" -depth -delete
    done
  else
    printf 'A reversão não terminou. Confira os locais preservados:\n' >&2
    printf '  %s\n' "${previous[@]}" "${stages[@]}" "$scratch" >&2
  fi
  exit "$status"
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
trap 'exit 129' HUP

printf 'Baixando a cópia privada do BitChord…\n'
gh release download "$tag" --repo "github.com/$repo" --dir "$scratch" \
  --pattern "$checksums" --pattern "$asset" ||
  fail 'Não foi possível baixar a cópia. Verifique a conexão e o acesso ao repositório pelo gh.'
[[ -f "$scratch/$checksums" && -f "$scratch/$asset" ]] || fail 'O backup na release está incompleto.'
read -r digest filename extra < "$scratch/$checksums" ||
  fail 'O arquivo SHA256SUMS está incompleto.'
[[ "$digest" =~ ^[[:xdigit:]]{64}$ && "$filename" == "$asset" && -z "$extra" ]] ||
  fail 'O arquivo SHA256SUMS não corresponde à cópia esperada.'
actual=$(sha256sum < "$scratch/$asset")
[[ "${actual%% *}" == "${digest,,}" ]] ||
  fail 'O SHA-256 do download não confere. Nenhuma instalação foi substituída.'

printf 'Verificando a chave e extraindo a cópia…\n'
mkdir -- "$scratch/gpg" "$scratch/unpacked"
if ! gpg --homedir "$scratch/gpg" --batch --no-symkey-cache --pinentry-mode loopback \
    --passphrase-file "$key" --decrypt -- "$scratch/$asset" |
    zstd -dc --quiet |
    tar -x --no-same-owner --no-same-permissions -f - -C "$scratch/unpacked" -- \
      "$app_relative" "$profile_relative"; then
  fail 'Não foi possível descriptografar e extrair a cópia. Confira a chave e o espaço livre.'
fi

app=$scratch/unpacked/$app_relative
profile=$scratch/unpacked/$profile_relative
[[ -x "$app/bitchord" && -s "$app/resources/app.asar" && -s "$app/bitchord.png" &&
   -d "$profile/IndexedDB" && -d "$profile/Local Storage" &&
   -d "$profile/Service Worker/CacheStorage" ]] ||
  fail 'A cópia não contém o aplicativo e o perfil completos.'
if ! libraries=$(LC_ALL=C ldd "$app/bitchord" 2>&1) || [[ "$libraries" == *'not found'* ]]; then
  printf '%s\n' "$libraries" >&2
  fail 'Faltam bibliotecas de execução do BitChord. Veja o README.'
fi

stage_for() {
  local destination=$1 parent stage
  parent=${destination%/*}
  mkdir -p -- "$parent"
  stage=$(mktemp -d "$parent/.bitchord-restore.XXXXXXXX")
  stages+=("$stage")
  destinations+=("$destination")
  previous+=("$destination.anterior-${stage##*.}")
  ! exists "${previous[-1]}" || fail "Já existe uma cópia anterior em ${previous[-1]}."
}

# Desktop Entry strings are escaped once on read, then Exec is parsed again.
desktop_exec_arg() {
  local value=$1 character index
  for ((index=0; index<${#value}; index++)); do
    character=${value:index:1}
    case "$character" in
      '\') printf '%s' '\\\\' ;;
      '"'|'$'|'`') printf '%s%s' '\\' "$character" ;;
      '%') printf '%%%%' ;;
      *) printf '%s' "$character" ;;
    esac
  done
}

app_dest=$data_dir/$app_relative
stage_for "$app_dest"
mv -T -- "$app" "${stages[-1]}/new"
stage_for "$config_dir/$profile_relative"
mv -T -- "$profile" "${stages[-1]}/new"
stage_for "$data_dir/applications/$launcher_name"
launcher=${stages[-1]}/new
icon=$app_dest/bitchord.png
cat > "$launcher" <<DESKTOP
[Desktop Entry]
Type=Application
Name=BitChord
Comment=Player de música
Exec=/usr/bin/env "$(desktop_exec_arg "$app_dest/bitchord")"
Icon=${icon//\\/\\\\}
Terminal=false
Categories=AudioVideo;Audio;Player;
StartupWMClass=BitChord
DESKTOP
chmod 644 -- "$launcher"
if command -v desktop-file-validate >/dev/null; then
  # The validator expects the filename extension, even for a file in staging.
  ln -- "$launcher" "${stages[-1]}/$launcher_name"
  desktop-file-validate "${stages[-1]}/$launcher_name"
fi

require_closed
printf 'Instalando o BitChord e restaurando o perfil…\n'
committing=true
for index in "${!destinations[@]}"; do
  if exists "${destinations[index]}"; then
    mv -T -- "${destinations[index]}" "${previous[index]}"
  fi
  mv -T -- "${stages[index]}/new" "${destinations[index]}"
done
committing=false

if command -v update-desktop-database >/dev/null; then
  update-desktop-database "$data_dir/applications" >/dev/null 2>&1 || true
fi
printf 'BitChord %s instalado. Abra BitChord no menu de aplicativos.\n' "$version"
for backup in "${previous[@]}"; do
  if exists "$backup"; then
    printf 'Cópia anterior preservada: %s\n' "$backup"
  fi
done
