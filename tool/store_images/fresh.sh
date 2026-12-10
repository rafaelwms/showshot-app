#!/bin/bash
# restart the debug app on the Mac (fresh state) and wait for its server
ssh -o BatchMode=yes rafaelwms@macbook '
python3 ~/projects/_claude-mac-release/tool/debug_client.py "quit" >/dev/null 2>&1; sleep 2
pkill -f "Show Shot.app/Contents/MacOS" 2>/dev/null; sleep 1
open "$HOME/projects/_claude-mac-release/build/macos/Build/Products/Debug/Show Shot.app"
for i in $(seq 1 20); do python3 -c "import socket;socket.create_connection((\"127.0.0.1\",47391),1)" 2>/dev/null && break; sleep 1; done; sleep 2; echo fresh-ok' 2>&1 | grep -v '^\*\*'
