#!/usr/bin/env bash

function operation_download {
    # Download source tree
    if [ ! -d "linux/.git" ]; then
        bu_info "Downloading kernel source tree"
        if ! git clone "https://git.kernel.org/pub/scm/linux/kernel/git/stable/linux.git" "linux"; then
            EXITCODE="${?}"
            bu_error "Failed to download kernel source tree (Git exited w/ code ${?})"
            exit "${EXITCODE}"
        fi
    else
        bu_warn "Downloading kernel source tree skipped"
    fi
    
    (
        # Change working directory to 'linux'
        cd "linux" || bu_crash "Failed to change working directory to 'linux'"
        
        # Fetch remote
        bu_info "Fetching remote"
        if ! git fetch origin; then
            EXITCODE="${?}"
            bu_error "Failed to fetch remote (Git exited w/ code ${?})"
            exit "${EXITCODE}"
        fi
        
        # Checkout specified commit
        bu_info "Checking out commit ${LINUX_COMMIT} (${LINUX_VERSION})"
        if ! git checkout "${LINUX_COMMIT}"; then
            EXITCODE="${?}"
            bu_error "Failed to checkout (Git exited w/ code ${?})"
            exit "${EXITCODE}"
        fi
    )
}
