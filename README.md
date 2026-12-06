# herdr-index

A [herdr](https://herdr.dev) plugin that numbers workspaces and tabs by their
position, the way tmux numbers sessions and windows.

```
1 api   2 web   3 dotfiles          workspaces
1   2 logs   3 server               tabs in the current workspace
```

* every workspace's name starts with its place in the list
* a tab you have named starts with its place in its workspace; unnamed tabs
  already show their number, and are left alone
* the numbers follow as workspaces and tabs open, close, move and get renamed,
  including when a tab or workspace goes because its last pane closed or its
  shell exited
* a number typed into a rename is replaced with the right one

Pair it with herdr's number keys to jump straight to what you see:

```toml
[keys]
switch_workspace = "prefix+1..9"
switch_tab = "alt+1..9"
```

herdr's own rename boxes start filled with the old name. The plugin's start
empty, for panes, tabs and workspaces; bind them in place of herdr's:

```toml
[keys]
rename_pane = ""
rename_tab = ""
rename_workspace = ""

[[keys.command]]
key = "prefix+r"
type = "plugin_action"
command = "karnull.herdr-index.rename-pane"

[[keys.command]]
key = "prefix+shift+r"
type = "plugin_action"
command = "karnull.herdr-index.rename-tab"

[[keys.command]]
key = "prefix+alt+r"
type = "plugin_action"
command = "karnull.herdr-index.rename-workspace"
```

Enter on an empty name, or ctrl+c, leaves the name as it was.

## Install

Needs herdr 0.9.5 or later, `sh` and `awk`, on Linux or macOS.

Clone it, then link the checkout:

```bash
git clone https://github.com/karnull/herdr-index.git ~/.local/share/herdr-index
herdr plugin link ~/.local/share/herdr-index
```

`herdr plugin install` can't fetch this repository, which uses SHA-256 object
IDs, so it is linked from a clone instead. Update it with `git pull` in the
checkout; herdr reads the new manifest and scripts the next time it runs them,
with no relinking or restart.

Plugins run where the panes live, so on a machine you reach with
`herdr machine add`, install it on that machine.

## How it works

herdr runs `renumber.sh` on startup and on every workspace, tab and pane event
that can change the order. Each run lists the workspaces or tabs once, works
out which labels are out of date with `awk`, and renames only those. A run
where nothing has changed costs one `herdr` list call.

Renaming a workspace that follows its folder's name fixes that name in place,
so it no longer changes when the folder does.

## Alternatives

If you'd rather keep your workspace names untouched, have a look at
[herdr-numbered-workspaces](https://github.com/abrose/herdr-numbered-workspaces).
It puts each workspace's number in a column of the sidebar instead of in its
name, which means adding a row token to your sidebar config.

This plugin writes the number into the name itself, so it shows wherever the
name does, and it numbers named tabs too, which herdr gives no way to annotate
otherwise.
