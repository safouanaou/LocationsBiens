#!/bin/zsh
set -eu
project_dir="${0:A:h}"
exec /usr/bin/python3 "$project_dir/scripts/configure_macos_tools.py" --launch
