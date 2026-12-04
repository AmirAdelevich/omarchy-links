# Sites

An Omarchy bar widget that keeps a list of sites one click away and opens them
in the default browser — Google Chrome here, whatever `xdg-settings` names.

![Sites panel](preview.png)

## Install

```bash
omarchy plugin add https://github.com/AmirAdelevich/omarchy-links --enable
```

Left click the globe for the list, right click the globe to open every site in
tabs. Each row opens its URL with `omarchy launch browser`, so the browser is
the one Omarchy has as default rather than a hard-coded one. Tabs open 350 ms
apart so Chrome keeps them all.

The list is laid out in two columns, and **Открыть все / Open all** sits next
to **Редактировать список / Edit the list**: the second button opens
`~/.config/omarchy-links/links.tsv` in `$EDITOR` in a terminal window, creating
the file from the shipped copy on first use. Add a line, close the editor, reopen
the panel — the new site is there.

From the terminal or a keybind:

```bash
omarchy-shell io.github.amiradelevich.links open       # show the list
omarchy-shell io.github.amiradelevich.links openAll    # open every site
omarchy-shell io.github.amiradelevich.links check      # check the server
```

## Server check

The panel also watches a VDS over SSH: **Check** prints uptime and load, memory,
disk and any failed systemd units in one go, and **Reboot** asks once before it
sends `systemctl reboot`.

Access is by SSH key — no password is stored or typed. Add the machine's key
once:

```bash
ssh-copy-id -i ~/.ssh/id_ed25519.pub -p 8965 root@31.58.85.5
```

Then describe the host in `~/.config/omarchy-links/server.conf`, outside this
repository since it is not a secret but does not belong in a public list:

```
host=31.58.85.5
port=8965
user=root
```

Without that file the server section stays hidden. The command runs as
arguments, not through a shell, so nothing in the panel is interpreted locally;
the host, port and user are validated against strict patterns on load.

## The list

The widget reads `~/.config/omarchy-links/links.tsv` and falls back to the
`links.tsv` shipped in this repository when that file does not exist yet:

```bash
mkdir -p ~/.config/omarchy-links
cp "$HOME/.config/omarchy/plugins/io.github.amiradelevich.links/links.tsv" \
   ~/.config/omarchy-links/links.tsv
$EDITOR ~/.config/omarchy-links/links.tsv
```

One site per line, name and URL separated by a tab, `#` starts a comment:

```
Proxy Roovy	https://proxy.roovy.ru/
Ozon	https://www.ozon.ru/
Яндекс Почта	https://mail.yandex.ru/
```

The shipped list opens the server pages of this machine (`proxy.roovy.ru`,
`ntfy`, Hermes, the bankruptcy dashboard) and the everyday sites: Ozon,
Wildberries, Yandex Market, Avito, Gosuslugi, Rosreestr and both mailboxes.
Links that carry a key or a password — the Hiddify admin panel for instance —
belong only in the local copy, because this repository is public.

Only plain `https://` URLs without quotes, spaces or shell punctuation are
accepted: the URL is passed to a shell command, so anything else is skipped at
load time. At most 40 entries and 80 characters per name are shown.

## License

MIT.
