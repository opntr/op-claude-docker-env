#!/usr/bin/env bash

git_top_level_directory() {
	git rev-parse --show-toplevel
}

check_swap_is_large_enough() {
	if [ $(uname) = "Linux" ]
	then
		free | awk '/Mem:/{ram=$2};
			    /Swap:/{swap=$2};
			    END{
				if (swap<ram) {
					print "ERROR: swap space is smaller than the physical amount of RAM";
					exit 1
				} else {
					exit 0
				}
			}'
	else
		return 0
	fi
}

check_laptop_mode() {
	local _lm

	if [ $(uname) = "Linux" ]
	then
		_lm=$(cat /proc/sys/vm/laptop_mode)
	fi

	[ "${_lm:-0}" != "0" ]
}
