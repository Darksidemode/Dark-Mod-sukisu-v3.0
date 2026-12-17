#!/bin/sh
set -eu
echo "SukiSU is configured as a built-in kernel component; the .ko build script is disabled. Build the full kernel with CONFIG_KSU=y."
exit 2
