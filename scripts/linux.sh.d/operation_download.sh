#!/usr/bin/env bash

function operation_download {
    local DOWNLOADED_KERNEL=false
    
    # Download source tree
    if [ ! -d "linux/.git" ]; then
        bu_info "Downloading kernel source tree"
        if ! git clone "https://git.kernel.org/pub/scm/linux/kernel/git/stable/linux.git" "linux"; then
            EXITCODE="${?}"
            bu_error "Failed to download kernel source tree (Git exited w/ code ${?})"
            exit "${EXITCODE}"
        fi
        DOWNLOADED_KERNEL=true
    else
        bu_warn "Downloading kernel source tree skipped"
    fi
    
    (
        # Change working directory to 'linux'
        bu_cd "linux"
        
        # Fetch remote
        bu_info "Fetching remote"
        if ! git fetch origin; then
            EXITCODE="${?}"
            bu_error "Failed to fetch remote (Git exited w/ code ${?})"
            exit "${EXITCODE}"
        fi
        
        # Clean built files (with user confirmation)
        if [ "${DOWNLOADED_KERNEL}" == "false" ]; then
            bu_info "Do you want to clean compiled files [RECOMMENDED]?"
            while true; do
                # Ask for input
                read -rsn1 -p "> " INPUT
                
                # Process input
                case "${INPUT,,}" in
                    "y")
                        echo "Yes, clean compiled files."
                        bu_info "Cleaning compiled files"
                        make clean || true
                        break
                        ;;
                    "n")
                        echo "No, do not clean compiled files."
                        break
                        ;;
                    *)
                        echo "<invalid input>"
                        ;;
                esac
            done
        fi
        
    
        # Reset patches (if patched)
        [ -f ".patched" ] && ( cd ..; operation_patches_reset; )
        
        # Checkout specified commit
        bu_info "Checking out commit ${LINUX_COMMIT} (${LINUX_VERSION})"
        if ! git checkout "${LINUX_COMMIT}"; then
            EXITCODE="${?}"
            bu_error "Failed to checkout (Git exited w/ code ${?})"
            exit "${EXITCODE}"
        fi
    )
}
