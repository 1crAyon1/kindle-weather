#!/bin/sh
# Start the station. Normally restarts the Kindle first, for a clean Wi-Fi state;
# "start.sh now" skips the restart.
. /mnt/us/extensions/weather/bin/common.sh
stop_station
install_system
rm -f "$LAST_REBOOT"
if [ "$1" = now ]; then launch_station; exit 0; fi
say "Restarting. Weather in about 3 min."
touch "$RESUME"
sleep 2
restart_kindle
