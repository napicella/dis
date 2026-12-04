#!/bin/bash
### -- Manifest
### provides: test/pkg-c
### distro: [test]
### optional_env: [GLOBAL_PARAM, EXCLUSIVE_PARAM, UNSET_PARAM]
### -- End
# optional_env: a set parameter is injected, one scoped to another package or
# not in the distro at all is left out, and the installer still runs.
echo "GLOBAL_PARAM=${GLOBAL_PARAM-<unset>}" >> /tmp/pkg-c-env
echo "EXCLUSIVE_PARAM=${EXCLUSIVE_PARAM-<unset>}" >> /tmp/pkg-c-env
echo "UNSET_PARAM=${UNSET_PARAM-<unset>}" >> /tmp/pkg-c-env
touch /tmp/pkg-c-ran
