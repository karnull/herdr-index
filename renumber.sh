#!/bin/sh

# Labels workspaces and named tabs with their position, so they stay numbered as
# they open, close and move; unnamed tabs already show their live number
herdr=${HERDR_BIN_PATH:-herdr}

# reads `herdr <kind> list`, printing "<id>\t<numbered label>" for each label out of date;
# for agents it reads the workspace, tab and agent lists in turn, printing
# "<pane id>\t<index>\t<workspace>\t<tab>" for each agent whose tokens are out of date
stale() {
    awk -v kind="$1" '
        function renumber(id, group,   name, numbered) {
            position[group]++
            if (kind == "tab" && label ~ /^[0-9]+$/) return
            name = label
            sub(/^[0-9]+ /, "", name)
            numbered = position[group] " " name
            if (numbered != label) print id "\t" numbered
        }
        function unnumbered(name) {
            sub(/^[0-9]+ /, "", name)
            return name
        }
        # the agent list runs in sidebar order, which is the order focus_agent numbers follow
        function reindex(   number, workspace, name) {
            number = ++agents
            workspace = number " " workspace_name[ws]
            # as herdr does for its own tab token, the tab is left out of a workspace with one
            name = tab_count[ws] > 1 && tab_label[tab] !~ /^[0-9]+$/ ? unnumbered(tab_label[tab]) : ""
            if (token["agent_index"] != number || token["agent_workspace"] != workspace || token["agent_tab"] != name)
                print pane "\t" number "\t" workspace "\t" name
        }
        function record() {
            if (kind == "tab" && tab != "") renumber(tab, ws)
            if (kind == "workspace" && ws != "") renumber(ws, "")
            if (kind != "agent") return
            if (pane != "") reindex()
            else if (tab != "") { tab_label[tab] = label; tab_count[ws]++ }
            else if (ws != "") workspace_name[ws] = unnumbered(label)
        }
        {
            for (i = 1; i <= length($0); i++) {
                c = substr($0, i, 1)
                # a worktree workspace carries its checkout as a nested object, read past like tokens
                if (c == "{" && (key == "tokens" || key == "worktree")) {
                    nested = key
                } else if (c == "{") {
                    tab = ws = pane = ""
                    split("", token)
                } else if (c == "}" && nested != "") {
                    nested = ""
                } else if (c == "}") {
                    record()
                    tab = ws = pane = ""
                } else if (c == "\"") {
                    str = ""
                    for (i++; (c = substr($0, i, 1)) != "\""; i++) {
                        if (c == "\\") c = substr($0, ++i, 1)
                        str = str c
                    }
                    if (substr($0, i + 1, 1) == ":") key = str
                    else if (nested == "tokens") token[key] = str
                    else if (nested != "") continue
                    else if (key == "tab_id") tab = str
                    else if (key == "workspace_id") ws = str
                    else if (key == "pane_id") pane = str
                    else if (key == "label") label = str
                }
            }
        }
    '
}

renumber() {
    "$herdr" "$1" list | stale "$1" | while IFS='	' read -r id label; do
        "$herdr" "$1" rename "$id" "$label" > /dev/null
    done
}

# reports each agent's sidebar number, with its workspace and tab names, as pane tokens
reindex() {
    agents=$("$herdr" agent list) || return
    case $agents in *'"pane_id"'*) ;; *) return ;; esac
    { "$herdr" workspace list; "$herdr" tab list; printf '%s\n' "$agents"; } |
        stale agent | while IFS='	' read -r pane index workspace tab; do
            "$herdr" pane report-metadata "$pane" --source karnull.herdr-index \
                --token "agent_index=$index" --token "agent_workspace=$workspace" \
                --token "agent_tab=$tab" > /dev/null
        done
}

# each list call covers every workspace; only what the event can have changed is checked
case $HERDR_PLUGIN_EVENT in
    tab.*) renumber tab; reindex ;;
    workspace.*) renumber workspace; reindex ;;
    pane.agent_detected) reindex ;;
    *) renumber workspace; renumber tab; reindex ;;
esac
