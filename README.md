# herdr-index

A [herdr](https://herdr.dev) plugin that numbers workspaces, tabs and agents by
their position, the way tmux numbers sessions and windows.

```
1 api   2 web   3 dotfiles          workspaces
1   2 logs   3 server               tabs in the current workspace
```

* every workspace's name starts with its place in the sidebar, worktrees
  included where the sidebar groups them under their repository; a worktree
  hidden in a collapsed group goes without a number until it shows again
* a tab you have named starts with its place in its workspace; unnamed tabs
  already show their number, and are left alone
* the numbers follow as workspaces and tabs open, close, move and get renamed,
  including when a tab or workspace goes because its last pane closed or its
  shell exited
* a number typed into a rename is replaced with the right one

![herdr with numbered workspaces, tabs and agents](.media/screenshot.png)

Pair it with herdr's number keys to jump straight to what you see:

```toml
[keys]
switch_workspace = "prefix+1..9"
switch_tab = "alt+1..9"
```

Agents are numbered too, in the order herdr's own agent keys count them. The
plugin reports the numbers as tokens on each agent's pane, for the agent list in
the sidebar to show in place of the workspace and tab numbers:

```
3 api · logs
claude
```

* `$agent_index` is the agent's number
* `$agent_workspace` is the agent's number and its workspace's name
* `$agent_tab` is its tab's name, left out for an unnamed tab or a workspace
  with only one tab, as herdr's own `tab` is

```toml
[keys]
focus_agent = "prefix+shift+1..9"

[ui.sidebar.agents]
rows = [["state_icon", "$agent_workspace", "$agent_tab"], ["agent"]]
```

The numbers follow the sidebar's default `agent_panel_sort = "spaces"`. With
`"priority"` the agent keys count in a different order, and the numbers shown
will not match them.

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

herdr runs `renumber.sh` on startup and on every workspace, tab, pane and agent
event that can change the order. Each run lists the workspaces or tabs once,
works out which labels are out of date with `awk`, and renames only those. It
then lists the agents and, if there are any, the workspaces and tabs again, and
reports tokens only for the agents whose numbers or names are out of date. A tab
or workspace event where nothing has changed costs two `herdr` list calls without
agents, and four with them.

herdr keeps whether a worktree group is collapsed in its client's state file,
not its API, so the plugin reads it from there. Collapsing or expanding a group
sends no event, so the workspace numbers below it catch up on the next one, such
as switching workspace.

Swapping two panes within a tab sends no event a plugin can follow, so agents
in that tab are renumbered on the next event that does.

Renaming a workspace that follows its folder's name fixes that name in place,
so it no longer changes when the folder does.

## Alternatives

[herdr-numbered-workspaces](https://github.com/abrose/herdr-numbered-workspaces)
numbers workspaces too. herdr-index does more:

* the number goes into the name itself, so it shows wherever the name does,
  with nothing to configure
* named tabs and agents are numbered as well
* rename boxes start empty

[herdr-convo-index](https://github.com/dzwduan/herdr-convo-index) indexes the
turns inside one agent conversation. herdr-index works a level up, numbering the
workspaces, tabs and agents you switch between, and runs on plain `sh` and
`awk` with nothing else to install.
