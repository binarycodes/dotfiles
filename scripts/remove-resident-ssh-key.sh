#!/usr/bin/env bash
#
# remove-resident-ssh-key.sh
#
# Delete a resident SSH key (FIDO2 discoverable credential) from a hardware
# security key. ssh-keygen cannot remove resident keys, so this drives
# libfido2's fido2-token: list authenticators -> list relying parties ->
# list credentials -> delete the selected one.
#
# Only the credential stored on the token is removed; local key files under
# ~/.ssh are left in place.

if ! command -v fido2-token >/dev/null 2>&1; then
    printf "fido2-token not found. install libfido2 (fido2-tools on debian/ubuntu).\n" >&2
    exit 1
fi

# choose <list>
# Prints a numbered list to stderr, prompts for a 1-based selection, and
# echoes the chosen line to stdout. Auto-selects when there is only one entry.
choose() {
    local list="$1" count choice line
    count=$(printf "%s\n" "$list" | wc -l)
    printf "%s\n" "$list" | awk '{ printf "  %d) %s\n", NR, $0 }' >&2
    if [ "$count" -le 1 ]; then
        printf "%s\n" "$list"
        return 0
    fi
    read -rp "select [1-$count]: " choice
    line=$(printf "%s\n" "$list" | sed -n "${choice}p")
    if [ -z "$line" ]; then
        printf "invalid selection.\n" >&2
        exit 1
    fi
    printf "%s\n" "$line"
}

# 1. authenticator
auth_list=$(fido2-token -L)
if [ -z "$auth_list" ]; then
    printf "no fido2 authenticator found. is the key inserted?\n" >&2
    exit 1
fi
printf "connected authenticators:\n" >&2
device_line=$(choose "$auth_list")
device=$(printf "%s\n" "$device_line" | sed 's/: .*//')
printf "using %s\n\n" "$device" >&2

# 2. relying party (fido2-token numbers these 0-based; strip that prefix)
rp_list=$(fido2-token -L -r "$device" | sed 's/^[0-9]*: //')
if [ -z "$rp_list" ]; then
    printf "no resident credentials on %s.\n" "$device" >&2
    exit 1
fi
printf "relying parties:\n" >&2
rp_line=$(choose "$rp_list")
read -r rp_hash rp_id <<< "$rp_line"

# 3. credential for the selected relying party
cred_list=$(fido2-token -L -k "$rp_id" "$device" | sed 's/^[0-9]*: //')
if [ -z "$cred_list" ]; then
    printf "no resident credentials for %s.\n" "$rp_id" >&2
    exit 1
fi
printf "credentials for %s:\n" "$rp_id" >&2
cred_line=$(choose "$cred_list")
read -r cred_id rest <<< "$cred_line"

# 4. confirm, then delete (irreversible)
printf "\ndeleting from %s:\n  %s\n" "$device" "$cred_line" >&2
read -rp "this cannot be undone. type 'yes' to continue: " confirm
if [ "$confirm" != "yes" ]; then
    printf "aborted.\n" >&2
    exit 0
fi

if fido2-token -D -i "$cred_id" "$device"; then
    printf "\ndeleted.\n" >&2
else
    printf "\ndeletion failed.\n" >&2
    exit 1
fi