# Backup pessoal do BitChord

A [cópia de 7 de dezembro de 2026](https://github.com/Liandersson/bitchord-backup/releases/tag/backup-2026-12-07)
inclui o BitChord Desktop 1.10.1-ptbr, o atalho e o perfil local, com
configurações, histórico disponível, cache e downloads offline.

## Instalar e restaurar

Em um Linux x86‑64 com glibc, instale o [GitHub CLI](https://github.com/cli/cli/blob/trunk/docs/install_linux.md),
GnuPG e zstd. O executor também usa Bash, GNU tar, coreutils, procps e
util-linux, normalmente já presentes em distribuições como Arch, Debian,
Ubuntu, Fedora e openSUSE. O player precisa das bibliotecas gráficas e de
áudio do Electron, como GTK 3, NSS e ALSA. O executor informa se detectar
uma biblioteca ausente.

Feche o BitChord, inclusive na bandeja, antes de restaurar. Entre com uma conta
do GitHub que tenha acesso ao repositório privado. Se já estiver conectado no
`gh`, pule o primeiro comando.

```bash
gh auth login
gh repo clone Liandersson/bitchord-backup
cd bitchord-backup
./executor.sh --key /caminho/para/recovery.key
```

Se a chave estiver em `~/.local/state/bitchord-backup/recovery.key`
(ou dentro de `$XDG_STATE_HOME`), basta rodar `./executor.sh`.
Mantenha uma cópia da chave fora deste computador. Ela é necessária para
abrir o backup e está separada do GitHub.

O executor baixa a release, confere o SHA-256, descriptografa a cópia
e instala o programa e o perfil na sua conta. Reserve cerca de 4 GB de
espaço livre se todos os diretórios estiverem no mesmo disco. Depois,
abra **BitChord** no menu de aplicativos.

Se já houver um perfil, uma instalação no mesmo caminho ou um atalho,
o executor preserva os anteriores como cópias ao lado dos originais.
Cada caminho preservado aparece no final da execução.

O backup inclui as faixas baixadas dentro do aplicativo. Para faixas de
uma biblioteca local externa, reconecte a pasta original no BitChord.
Em outro sistema, algumas contas podem pedir login novamente, porque
o chaveiro do sistema fica fora do perfil. O executável desta cópia
requer x86‑64 e glibc. Edições ARM e Alpine com musl precisam de outro
executável.
