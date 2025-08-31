#!/usr/bin/env bash
# shellcheck disable=SC1091


# Strict mode
set -euo pipefail


# Source bashutils
if [ ! -f "$(basename "$(dirname "${0}")")/bashutils/bashutils.sh" ]; then
    echo ":: Error: 'bashutils.sh' is missing."
    echo "          Did you forget to 'git submodule update --init --recursive'?"
    exit 1
fi

source "$(basename "$(dirname "${0}")")/bashutils/bashutils.sh"


# Verify that script is working in patchset source tree
if [ "${PWD}" != "$(realpath "$(dirname "${0}")/..")" ]; then
    bu_error "Script wasn't executed in Tachyon patchset source tree"
    exit 1
fi


# Source metadata
source "metadata" || bu_crash "Failed to source metadata"


# Operations
# -> help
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

# -> download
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

# -> patches-apply
function operation_patches_apply {
    # Check if kernel source tree is present
    if [ ! -d "linux/.git" ]; then
        bu_error "Kernel source tree not present.\nPlease execute 'download' first"
        exit 1
    fi
    
    # Create patchlist
    PATCHLISTS="${@}"
    [ -z "${PATCHLISTS}" ] && PATCHLISTS="${TACHYON_PATCHLISTS//.txt/}"
    
    # Verify that all patchlists and their patches are valid
    ERROR=false
    for PATCHLIST in ${PATCHLISTS}; do
        if [ ! -f "${PATCHLIST}.txt" ]; then
            bu_error "Patchlist '${PATCHLIST}' could not be found"
            ERROR=true
            continue
        fi
        
        while IFS= read -r PATCH; do
            # Skip lines not containing patches
            [[ ! "${PATCH}" == *".patch" ]] && continue
            
            if [ ! -f "patches/${PATCH}" ]; then
                bu_error "Patch '${PATCH}' specified in patchlist '${PATCHLIST}' could not be found"
                ERROR=true
            fi
        done < "${PATCHLIST}.txt"
    done
    
    [ "${ERROR}" == "true" ] && exit 1
    
    # Change working directory to kernel source tree
    cd "linux" || bu_crash "Failed to change working directory to 'linux'"
    
    # Reset patches (if already patched)
    [ -f ".patched" ] && ( cd ..; operation_patches_reset; )
    touch ".patched"
    
    for PATCHLIST in ${PATCHLISTS}; do
        bu_info "Applying patch list '${PATCHLIST}'"
        
        while IFS= read -r PATCH; do
            # Skip lines not containing patches
            [[ ! "${PATCH}" == *".patch" ]] && continue
            
            bu_info "Applying patch '${PATCH}'"
            
            patch -sNp1 -i "../patches/${PATCH}" || true
        done < "../${PATCHLIST}.txt"
    done
}

# -> patches-reset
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


# Select operation to execute
OPERATION="${1:-""}"
shift || true

case "${OPERATION}" in
    "help"|"--help"|"-h") operation_help          "${@}" ;;
    "download")           operation_download      "${@}" ;;
    "patches-apply")      operation_patches_apply "${@}" ;;
    "patches-reset")      operation_patches_reset "${@}" ;;
    "")
        bu_error "No operation was specified.\nTry 'help' for a list of all operations."
        exit 1
        ;;
    *)
        bu_error "Invalid operation '${OPERATION}'\nTry 'help' for a list of all operations."
        exit 1
        ;;
esac
