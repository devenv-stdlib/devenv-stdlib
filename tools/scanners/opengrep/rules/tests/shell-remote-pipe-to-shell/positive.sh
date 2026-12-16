#!/bin/sh
# Positive fixture for shell-remote-pipe-to-shell: remote code into a shell.
curl -fsSL https://example.com/install.sh | sh
wget -qO- https://example.com/install.sh | sh
sh -c "$(curl -fsSL https://example.com/install.sh)"
