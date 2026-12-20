#!/bin/bash

registry=$1
msgarg=$2

if [ -z "$registry" ]; then
	echo "Usage:"
	echo "     $0 <redfish registry> <argument>"
	exit
fi

# Log events
journal-send << EOF
MESSAGE=
PRIORITY=
SEVERITY=
REDFISH_MESSAGE_ID=$registry
REDFISH_MESSAGE_ARGS=$msgarg
EOF
