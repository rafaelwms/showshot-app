#!/bin/bash
# runs debug_client on the Mac with the given commands
ssh -o BatchMode=yes rafaelwms@macbook "cd ~/projects/_claude-mac-release && python3 tool/debug_client.py $(printf "'%s' " "$@")" 2>&1 | grep -v '^\*\*'
