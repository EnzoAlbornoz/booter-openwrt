#!/usr/bin/env bash
. packages/booter/files/booter.init

config_load() { :; }
config_get_bool() { local opt="cfg_$3"; printf -v "$1" %s "${!opt:-$4}"; }
config_get() { printf -v "$1" %s "${!3}"; }
config_list_foreach() { "$3" one; "$3" two; }
procd_open_instance() { :; }
procd_close_instance() { :; }
procd_set_param() {
    if [ "$1" = command ]; then
        shift
        printf '%s\n' "$@"
    fi
}
procd_append_param() { procd_set_param "$@"; }

cfg_enabled=$1
api_port=50085
cfg_disable_dhcp_proxy_broadcast=1
extra_kernel_args='a=1 b=$(echo unsafe) *'
start_service
