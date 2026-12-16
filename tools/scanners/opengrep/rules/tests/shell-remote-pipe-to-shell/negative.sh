#!/bin/sh
# Negative fixture for shell-remote-pipe-to-shell: download, then run.
curl -fsSL -o install.sh https://example.com/install.sh
sh ./install.sh
curl -fsSL https://example.com/data.json | jq .
