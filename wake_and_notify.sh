#!/bin/bash

ARP_PATH="/usr/sbin/arp"

ip_to_mac() {
        result="$($ARP_PATH -a | grep $1 | sed -E 's/.* at (([[:xdigit:]]{2}:){5}[[:xdigit:]]{2}) .*/\1/')"
        echo $result
}

mac_to_ip() {
        result="$($ARP_PATH -a | grep $1 | sed -E 's/.*\(([0-9]{1,3}(\.[0-9]{1,3}){3})\).*/\1/')"
        echo $result
}

ip_mac_to_hostname() {
	result="$($ARP_PATH -a | grep $1 | sed -E 's/^([[:alnum:]][[:alnum:].-]*[[:alnum:]])[[:space:]]+\(.*/\1/')"
	echo $result
}

host_to_ip() {
	result="$(dig +short $1)"
	echo $result
}

is_host_up() {
	ping -c 1 "$1" &>/dev/null && echo 1 || echo 0
}

poll_host() {
	time_elapsed=0
	IP_ADDR=$1
	HOST=$2
	if [ `is_host_up $IP_ADDR` -eq 1 ]; then
		notify-send -a "$0" "Wake-on-LAN complete" "Host <i>$HOST ($IP_ADDR)</i> is up!"
	else
		while [ `is_host_up $IP_ADDR` -ne 1 ]; do
			sleep 1
			let "time_elapsed++"
			if [ "$time_elapsed" -ge 120 ]; then
				notify-send -a "$0" "Wake-on-LAN failed" "Host <i>$HOST ($IP_ADDR)</i> still not up after 120 seconds--<b>please check!</b>"
				exit 1
			fi
		done
		notify-send -a "$0" "Wake-on-LAN complete" "Host <i>$HOST ($IP_ADDR)</i> is up!"
	fi
}

if [ "$#" -ne 1 ]; then
	echo "Illegal number of arguments; expecting exactly one hostname, IP address, or hardware address"
	exit 1
fi

HW_ADDR_REGEX="^([[:xdigit:]]{2}([:-])){5}[[:xdigit:]]{2}$"
IP_ADDR_REGEX="^([0-9]{1,3}\.){3}[0-9]{1,3}$"
HOSTNAME_REGEX="^[[:alnum:]]([[:alnum:]-]*[[:alnum:]])?(\.[[:alnum:]]([[:alnum:]-]*[[:alnum:]])?)*\.?$"

if [[ "$1" =~ $HW_ADDR_REGEX ]]; then
	HW_ADDR=$1
	IP_ADDR=$(mac_to_ip $HW_ADDR)
	HOST=$(ip_mac_to_hostname $HW_ADDR)
elif [[ "$1" =~ $IP_ADDR_REGEX ]]; then
	IP_ADDR=$1
	HW_ADDR=$(ip_to_mac $IP_ADDR)
	HOST=$(ip_mac_to_hostname $IP_ADDR)
elif [[ "$1" =~ $HOSTNAME_REGEX ]]; then
	HOST=$1
	IP_ADDR=$(host_to_ip $HOST)
	if [ -z $IP_ADDR ]; then
		echo "Cannot resolve hostname: $HOST"
		exit 1
	fi
	HW_ADDR=$(ip_to_mac $IP_ADDR)
else
	echo "invalid target: $1"
	exit 1
fi

if [ -z "$HW_ADDR" ]; then
	echo "Cannot find HW address for $HOST ($IP_ADDR) in ARP cache!"
	exit 1
fi
if [ -z "$IP_ADDR" ]; then
	echo "Cannot find IP address for HW address $HW_ADDR in ARP cache!"
	exit 1
fi
if [ -z "$HOST" ]; then
	HOST="$IP_ADDR"
fi
wol "$HW_ADDR"
poll_host $IP_ADDR $HOST
exit 0
