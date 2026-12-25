#!/bin/sh
# Run by the start-up job at every boot. Only continues if the last restart was
# asked for by the station, so holding the power button always gives you a
# normal Kindle.
. /mnt/us/extensions/weather/bin/common.sh
[ -f "$RESUME" ] || exit 0
rm -f "$RESUME"; sync
launch_station
