#!/bin/sh
set -eu

IFS= read -r message < "${0%/*}/../share/greeting/message.txt"
printf '%s\n' "$message"
