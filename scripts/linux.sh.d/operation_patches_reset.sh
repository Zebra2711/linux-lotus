#!/usr/bin/env bash

function operation_patches_reset {
    # Check if kernel source tree is present
    if [ ! -d "linux/.git" ]; then
        bu_error "Kernel source tree not present.\nPlease execute 'download' first"
        exit 1
    fi
    
    # Change working directory to kernel source tree
    cd "linux" || bu_crash "Failed to change working directory to 'linux'"
    
    # Reset source tree modifications
    bu_info "Resetting source tree modifications"
    git reset --hard
}
