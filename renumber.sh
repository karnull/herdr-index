#!/bin/sh

# Labels workspaces and named tabs with their position, so they stay numbered as
# they open, close and move; unnamed tabs already show their live number
herdr=${HERDR_BIN_PATH:-herdr}

# reads `herdr <kind> list`, printing "<id>\t<numbered label>" for each label out of date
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
        {
            for (i = 1; i <= length($0); i++) {
                c = substr($0, i, 1)
                if (c == "{") {
                    tab = ws = ""
                } else if (c == "}") {
                    if (kind == "tab" && tab != "") renumber(tab, ws)
                    if (kind == "workspace" && ws != "") renumber(ws, "")
                    tab = ws = ""
                } else if (c == "\"") {
                    str = ""
                    for (i++; (c = substr($0, i, 1)) != "\""; i++) {
                        if (c == "\\") c = substr($0, ++i, 1)
                        str = str c
                    }
                    if (substr($0, i + 1, 1) == ":") key = str
                    else if (key == "tab_id") tab = str
                    else if (key == "workspace_id") ws = str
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

# each list call covers every workspace; only what the event can have changed is checked
case $HERDR_PLUGIN_EVENT in
    tab.*) renumber tab ;;
    workspace.*) renumber workspace ;;
    *) renumber workspace; renumber tab ;;
esac
