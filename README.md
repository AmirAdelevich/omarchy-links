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

From the terminal or a keybind:

```bash
omarchy-shell io.github.amiradelevich.links open       # show the list
omarchy-shell io.github.amiradelevich.links openAll    # open every site
```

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
Маркетплейс плагинов Omarchy	https://plugins.omarchy.org/
Proxy Roovy	https://proxy.roovy.ru/
```

Only plain `https://` URLs without quotes, spaces or shell punctuation are
accepted: the URL is passed to a shell command, so anything else is skipped at
load time. At most 40 entries and 80 characters per name are shown.

## License

MIT.
