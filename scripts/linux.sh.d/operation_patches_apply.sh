#!/usr/bin/env bash

function operation_patches_apply {
    # Check if kernel source tree is present
    if [ ! -d "linux/.git" ]; then
        bu_error "Kernel source tree not present.\nPlease execute 'download' first"
        exit 1
    fi
    
    # Create patchlist
    PATCHLISTS="${*}"
    [ -z "${PATCHLISTS}" ] && PATCHLISTS="${TACHYON_PATCHLISTS//.txt/}"
    
    bu_verb "Using patchlists: ${PATCHLISTS// /, }"
    
    # Verify that all patchlists and their patches are valid
    bu_verb "Verifying patchlists and their patches"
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
    touch ".patched" || bu_crash "Failed to set patched bit"
    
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
