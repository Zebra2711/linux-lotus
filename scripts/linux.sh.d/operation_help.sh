#!/usr/bin/env bash

function operation_help {
    bu_info "$(cat << EOF
${0} <operation>

Allows for easier Linux source tree management.

OPERATIONS
  help                         Print this help message and exit.
  download                     Downloads or update the kernel source tree.
  patches-apply [files...]     (Re-)Applies the specified patchlists (without
                                their '.txt' extensions). Specifying no
                                files results in all patches being applied.
  patches-intapply [files...]  (Re-)pplies the specified patchlists (without
                                their '.txt' extensions) with the ability
                                to autocorrect patch files, alternatively
                                launching \$EDITOR. Specifying no files
                                results in all patches being applied.
  patches-reset                Reverts all previous applied patches.
EOF
)"
}
