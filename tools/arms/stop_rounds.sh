#!/bin/bash
# Closes only the windowless servers and clients that rounds.sh started, by their port.
powershell -NoProfile -Command "Get-CimInstance Win32_Process | Where-Object { \$_.CommandLine -match 'port ${PORT:-28696}' -and \$_.Name -match 'Godot' } | ForEach-Object { Stop-Process -Id \$_.ProcessId -Force -ErrorAction SilentlyContinue }"
