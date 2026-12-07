#!/bin/sh
set -eu

IFS= read -r message < "${0%/*}/resources/message.txt"
printf '%s\n' "$message"
