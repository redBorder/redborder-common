#!/bin/bash

#######################################################################
# Copyright (c) 2026 ENEO Tecnología S.L.
# This file is part of redBorder.
# redBorder is free software: you can redistribute it and/or modify
# it under the terms of the GNU Affero General Public License License as published by
# the Free Software Foundation, either version 3 of the License, or
# (at your option) any later version.
# redBorder is distributed in the hope that it will be useful,
# but WITHOUT ANY WARRANTY; without even the implied warranty of
# MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
# GNU Affero General Public License License for more details.
# You should have received a copy of the GNU Affero General Public License License
# along with redBorder. If not, see <http://www.gnu.org/licenses/>.
#######################################################################

# Monitors of redborder-monitor that need root, read in advance.
#
#   rb_root_monitors.sh -r          (root, rb-root-monitors.timer)
#     runs the commands into $CACHE, only the ones that apply to this node:
#       cache_hits                                    page cache hit ratio (cachestat,
#                                                     eBPF), when Kafka runs here
#       system_temp, peripheral_temp, pch_temp, fan   IPMI (ipmitool needs root and
#                                                     /dev/ipmi0), when the node has it
#     Each command has its own timeout (CMD_TIMEOUT), so a hung BMC does not hold the
#     others. A command that fails keeps the last good reading of its monitor, with the
#     time it was read.
#   rb_root_monitors.sh -m <monitor> (redborder-monitor, without root)
#     prints the value of a monitor from $CACHE; nothing (exit 1) when that reading is
#     older than MAX_AGE or there is none. Note that redborder-monitor publishes 0 for a
#     system command that fails or prints nothing (as with the sudo commands before).
#
# $CACHE has one line per monitor: "<monitor> <epoch of the reading> <value>".
#
# redborder-monitor runs with NoNewPrivileges and PrivateDevices: it cannot use
# sudo nor see /dev/ipmi0. The commands and their output are the ones its
# monitors ran with sudo before.

CACHE_DIR=/run/rb_root_monitors
CACHE=$CACHE_DIR/status
MAX_AGE=180
# 5 commands x 8 s stay below TimeoutStartSec=50 of rb-root-monitors.service
CMD_TIMEOUT=8
SENSOR=/usr/lib/redborder/bin/rb_get_sensor.sh
CACHESTAT=/usr/share/bcc/tools/cachestat

usage() {
  echo "Usage: $0 -r | -m <system_temp|peripheral_temp|pch_temp|fan|cache_hits>" >&2
  exit 1
}

refresh=0
monitor=""
while getopts "rm:h" opt; do
  case $opt in
    r) refresh=1 ;;
    m) monitor=$OPTARG ;;
    *) usage ;;
  esac
done

ipmi_device() {
  [ -e /dev/ipmi0 ] || [ -e /dev/ipmi/0 ] || [ -e /dev/ipmidev/0 ]
}

# "<epoch> <value>" of a monitor in $CACHE (lines of the old format, "<monitor> <value>",
# take the time of the file)
cached() {
  [ -r "$CACHE" ] || return 1
  awk -v m="$1" -v mtime="$(stat -c %Y "$CACHE")" '
    $1 == m && NF >= 3 && $2 ~ /^[0-9]+$/ { v = $0; sub(/^[^ ]+ [^ ]+ /, "", v); print $2, v; found = 1; exit }
    $1 == m && NF == 2 { print mtime, $2; found = 1; exit }
    END { exit !found }' "$CACHE"
}

# Runs a command line with its timeout (the whole process group, ipmitool included):
# "<monitor> <now> <value>" when it gives a value, otherwise the last good reading of
# the monitor, if there is one
put() {
  local name=$1 command=$2 value previous
  value=$(timeout -k 2 "$CMD_TIMEOUT" bash -c "$command" 2>/dev/null | head -n 1)
  if [ -n "$value" ]; then
    echo "$name $(date +%s) $value"
  elif previous=$(cached "$name"); then
    echo "$name $previous"
  fi
}

refresh_cache() {
  local tmp
  tmp=$(mktemp "$CACHE_DIR/status.XXXXXX") || return
  {
    if [ -x "$CACHESTAT" ] && systemctl -q is-active kafka; then
      put cache_hits "$CACHESTAT 1 1 | awk 'NR==2 {sub(/%/, \"\"); print \$4}'"
    fi
    if ipmi_device && [ -x "$SENSOR" ]; then
      put system_temp "$SENSOR -t Temperature -s 'System Temp'"
      put peripheral_temp "$SENSOR -t Temperature -s 'Peripheral[ Temp]*'"
      put pch_temp "$SENSOR -t Temperature -s 'PCH Temp'"
      put fan "$SENSOR -t Fan -a -s 'FAN[ ]*'"
    fi
  } > "$tmp"
  chmod 0644 "$tmp"
  mv -f "$tmp" "$CACHE"
}

if [ $refresh -eq 1 ]; then
  [ "$(id -u)" = 0 ] || { echo "$0 -r needs root" >&2; exit 1; }
  mkdir -p "$CACHE_DIR" && chmod 0755 "$CACHE_DIR"
  exec 9>"$CACHE_DIR/lock"
  flock -w 20 9 || exit 1
  refresh_cache
  exit $?
fi

[ -n "$monitor" ] || usage
reading=$(cached "$monitor") || exit 1
read -r when value <<< "$reading"
[ -n "$value" ] && [ $(( $(date +%s) - when )) -lt $MAX_AGE ] || exit 1
echo "$value"
