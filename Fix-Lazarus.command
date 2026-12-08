#!/bin/zsh
set -eu
project_dir="${0:A:h}"
print 'Close all Lazarus setup windows before running this repair.'
if /usr/bin/python3 "$project_dir/scripts/configure_macos_tools.py" --install-defaults --launch; then
  print 'Settings saved. The old settings have timestamped backups.'
else
  print 'Repair or launch failed. Please share the error displayed above.'
fi
read -r '?Press Enter to close this window.'
