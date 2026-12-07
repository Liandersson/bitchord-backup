# Backup pessoal do BitChord

A cópia de 7 de dezembro de 2026 está em [Releases](https://github.com/Liandersson/bitchord-backup/releases/tag/backup-2026-12-07).
Ela contém o BitChord Desktop 1.10.1-ptbr para Linux x86-64, seu atalho e
o perfil local do aplicativo, com configurações, bancos, histórico disponível,
cache e downloads offline.

O arquivo está criptografado com GnuPG e AES-256. A chave de recuperação
ficou separada no PC que criou a cópia, em
`~/.local/state/bitchord-backup/recovery.key` (ou dentro de
`$XDG_STATE_HOME`, se configurado). Guarde uma cópia da chave em local
seguro e independente desse PC.

## Conferir e extrair

Baixe os arquivos da release. Em um terminal Linux com GnuPG, zstd e GNU tar,
abra a pasta dos arquivos e execute os comandos abaixo. Ajuste `recovery`
se a chave estiver em outro lugar.

```bash
set -o pipefail
recovery="${XDG_STATE_HOME:-$HOME/.local/state}/bitchord-backup/recovery.key"
archive="BitChord-1.10.1-ptbr-2026-12-07.tar.zst.gpg"
sha256sum -c SHA256SUMS.txt &&
  restore="$(mktemp -d "${TMPDIR:-/tmp}/bitchord-restaurado.XXXXXX")" &&
  gpg --batch --no-symkey-cache --pinentry-mode loopback \
    --passphrase-file "$recovery" --decrypt "$archive" \
    | zstd -dc | tar -x --no-same-owner -f - -C "$restore"
printf 'Pasta temporária: %s\n' "${restore:-}"
```

## Colocar a cópia em uso

1. Feche o BitChord e guarde uma cópia do perfil existente, caso haja um.
2. Mova a pasta extraída `@bitchord` para `$XDG_CONFIG_HOME` (por padrão, `~/.config`).
3. Mova `bitchord-linux/1.10.1-ptbr` para a pasta correspondente em
   `$XDG_DATA_HOME` (por padrão, `~/.local/share`).
4. Se precisar recriar a entrada do menu, copie
   `applications/in.bitchord.desktop.desktop` para
   `$XDG_DATA_HOME/applications`. Ajuste `Exec` e `Icon` no atalho
   se o usuário ou o diretório de instalação for diferente.

O chaveiro do sistema é independente do perfil. Em outro sistema, contas
podem pedir login de novo. Para faixas de uma biblioteca local externa,
reconecte a pasta original no BitChord. O backup inclui as faixas baixadas
dentro do aplicativo.
