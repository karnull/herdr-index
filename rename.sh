#!/bin/sh

# Asks for a pane, tab or workspace name in an empty box, rather than herdr's own box
# holding the old name to delete first
herdr=${HERDR_BIN_PATH:-herdr}
kind=$1

case $kind in
    pane) key=focused_pane_id ;;
    tab) key=tab_id ;;
    workspace) key=workspace_id ;;
    *) exit 1 ;;
esac

# the popup opens over the pane being renamed, so its ids are in the context
id=${HERDR_PLUGIN_CONTEXT_JSON#*\"$key\":\"}
[ "$id" != "$HERDR_PLUGIN_CONTEXT_JSON" ] || exit 1
id=${id%%\"*}

printf '%s name: ' "$kind"
read -r name && [ -n "$name" ] && "$herdr" "$kind" rename "$id" "$name" > /dev/null
