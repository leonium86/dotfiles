#!/bin/sh
# Runs upon waking from suspend/hibernate to keep BD PROCHOT disabled
if [ "$1" = "post" ]; then
    /usr/local/bin/bdprochot off > /dev/null 2>&1
fi
