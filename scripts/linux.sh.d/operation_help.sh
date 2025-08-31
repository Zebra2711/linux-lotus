#!/usr/bin/env bash

function operation_help {
    bu_info "$(cat << EOF
${0} <operation>

Allows for easier Linux source tree management.

OPERATIONS
  help                         Print this help message and exit.
  download                     Downloads or update the kernel source tree.
  patches-apply [files...]     (Re-)Applies the specified patches (without
                                their '.txt' extensions). Specifying no
                                files results in all patches being applied.
  patches-reset                Reverts all previous applied patches.
EOF
)"
}
