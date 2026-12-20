#!/bin/bash

host_already_on() {
	systemctl start --no-block --job-mode=fail "obmc-host-already-on@${1:-0}.target"
}

# Time out checking for Host ON is 10 minutes: with a lot of memory installed the
# host needs several minutes to boot.
cnt=600
was_on=0
while [ "$cnt" -gt 0 ];
do
	cnt=$((cnt - 1))
	# Do not keep waiting for a host that was turned off again: that holds up
	# the next request to turn it on
	if [ "$(ampere_power_util.sh status)" = "on" ]; then
		was_on=1
	elif [ "$was_on" = 1 ]; then
		echo "The host was turned off"
		exit 0
	fi
	# gpiofind prints "<chip> <offset>", which must be split into two arguments
	# shellcheck disable=SC2046
	if [ "$(gpioget $(gpiofind host0-ready))" = "1" ]; then
		if command -v ampere_driver_binder.sh;
		then
			ampere_driver_binder.sh
		fi
		# The driver binder also returns when the host is turned off
		if [ "$(ampere_power_util.sh status)" = "on" ]; then
			host_already_on "$1"
		fi
		exit 0
	fi
	sleep 1
done

# Not a failure, which would quiesce the host: it may be waiting for someone
echo "The host firmware is not ready after 10 minutes"
host_already_on "$1"
exit 0
