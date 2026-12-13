#!/bin/sh

# Labels workspaces and named tabs with their position, so they stay numbered as
# they open, close and move; unnamed tabs already show their live number
herdr=${HERDR_BIN_PATH:-herdr}

# reads `herdr <kind> list`, printing "<id>\t<numbered label>" for each label out of date;
# for agents it reads the workspace, tab and agent lists in turn, printing
# "<pane id>\t<index>\t<workspace>\t<tab>" for each agent whose tokens are out of date
stale() {
    awk -v kind="$1" '
        function renumber(id, group) {
            position[group]++
            if (kind == "tab" && label ~ /^[0-9]+$/) return
            relabel(id, label, position[group])
        }
        # a label with no number to show loses the one it had
        function relabel(id, label, number,   numbered) {
            numbered = unnumbered(label)
            if (number) numbered = number " " numbered
            if (numbered != label) print id "\t" numbered
        }
        function show(n) {
            visible[n] = ++shown
        }
        # mirrors the sidebar, which the number keys follow: a repository open in two or more
        # workspaces, one of them its main checkout, is grouped where it first appears, main
        # checkout first; a collapsed group shows only that and the focused workspace
        function renumber_workspaces(   n, m, group) {
            for (n = 1; n <= workspaces; n++) {
                if (repo[n] == "") continue
                members[repo[n]]++
                if (!linked[n] && !(repo[n] in head)) head[repo[n]] = n
            }
            for (n = 1; n <= workspaces; n++) {
                group = repo[n]
                if (!(group in head) || members[group] < 2) show(n)
                else if (!(group in placed)) {
                    placed[group] = 1
                    show(head[group])
                    for (m = 1; m <= workspaces; m++)
                        if (repo[m] == group && m != head[group] && (!(group in collapsed) || focus[m])) show(m)
                }
            }
            for (n = 1; n <= workspaces; n++) relabel(workspace_id[n], workspace_label[n], visible[n])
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
            if (kind == "workspace" && ws != "") {
                workspace_id[++workspaces] = ws
                workspace_label[workspaces] = label
                repo[workspaces] = repo_key
                linked[workspaces] = is_linked
                focus[workspaces] = focused
            }
            if (kind != "agent") return
            if (pane != "") reindex()
            else if (tab != "") { tab_label[tab] = label; tab_count[ws]++ }
            else if (ws != "") workspace_name[ws] = unnumbered(label)
        }
        {
            for (i = 1; i <= length($0); i++) {
                c = substr($0, i, 1)
                # a worktree workspace carries its checkout as a nested object
                if (c == "{" && (key == "tokens" || key == "worktree")) {
                    nested = key
                } else if (c == "{") {
                    tab = ws = pane = repo_key = ""
                    is_linked = focused = 0
                    split("", token)
                } else if (c == "}" && nested != "") {
                    nested = ""
                } else if (c == "}") {
                    record()
                    tab = ws = pane = repo_key = ""
                    is_linked = focused = 0
                } else if (c == "t" || c == "f") {
                    # outside a string, only true and false start with these
                    if (nested == "worktree" && key == "is_linked_worktree") is_linked = c == "t"
                    else if (nested == "" && key == "focused") focused = c == "t"
                } else if (c == "\"") {
                    str = ""
                    for (i++; (c = substr($0, i, 1)) != "\""; i++) {
                        if (c == "\\") c = substr($0, ++i, 1)
                        str = str c
                    }
                    if (substr($0, i + 1, 1) == ":") key = str
                    else if (nested == "tokens") token[key] = str
                    else if (nested == "worktree" && key == "repo_key") repo_key = str
                    else if (nested != "") continue
                    else if (key == "collapsed_groups") collapsed[str] = 1
                    else if (key == "tab_id") tab = str
                    else if (key == "workspace_id") ws = str
                    else if (key == "pane_id") pane = str
                    else if (key == "label") label = str
                }
            }
        }
        END {
            if (kind == "workspace") renumber_workspaces()
        }
    '
}

# FNV-1a 64 of a string, a byte at a time, as herdr names its client files
fnv1a() {
    LC_ALL=C awk -v s="$1" '
        function xor(a, b,   bit, r) {
            for (bit = 1; bit < 256; bit *= 2)
                if ((int(a / bit) + int(b / bit)) % 2) r += bit
            return r
        }
        BEGIN {
            for (i = 1; i < 256; i++) byte[sprintf("%c", i)] = i
            # the 64-bit hash as eight bytes, least significant first; awk has no 64-bit integers
            split("37 35 34 132 228 156 242 203", h)
            for (i = 1; i <= length(s); i++) {
                h[1] = xor(h[1], byte[substr(s, i, 1)])
                # multiplies by the FNV prime, 2^40 + 435
                for (k = 1; k <= 8; k++) old[k] = h[k]
                carry = 0
                for (k = 1; k <= 8; k++) {
                    t = old[k] * 435 + (k > 5 ? old[k - 5] : 0) + carry
                    h[k] = t % 256
                    carry = int(t / 256)
                }
            }
            for (k = 8; k >= 1; k--) printf "%02x", h[k]
        }
    '
}

# herdr keeps sidebar collapse nowhere in its API, only in the client's own state file
client_state() {
    case $HERDR_SOCKET_PATH in *.sock) ;; *) return ;; esac
    state=${HERDR_PLUGIN_STATE_DIR%/plugins/*}
    state=${state:-${XDG_STATE_HOME:-$HOME/.local/state}/herdr}
    cat "$state/client-shell/local-$(fnv1a "${HERDR_SOCKET_PATH%.sock}-client.sock").json" 2> /dev/null
}

renumber() {
    { [ "$1" != workspace ] || client_state; "$herdr" "$1" list; } | stale "$1" | while IFS='	' read -r id label; do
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
    workspace.focused) renumber workspace ;;
    workspace.*) renumber workspace; reindex ;;
    pane.agent_detected) reindex ;;
    *) renumber workspace; renumber tab; reindex ;;
esac
