#!/bin/bash
__DEFAULT_ENV_VERBOSE=${__DEFAULT_ENV_VERBOSE:-false}

# Define default environment variables
declare -A default_values=(
    [ACME_ISSUE_ENABLE]="true"
    [ACME_DRY_RUN]="false"
    [ACME_DEBUG]="false"
    [ACME_ISSUE_FORCE]="false"
    [ACME_ISSUE_SERVER]="zerossl"
    [ACME_CA_MAIL]=""
    [ACME_ISSUE_KEY_LENGTH]="ec-256"
    [ACME_ISSUE_WILDCARD]="false"
    [ACME_DNS_PROVIDER]="dns_cf"
    [ACME_DNS_CONFIG_SH]=""
    [CF_Account_ID_FILE]=""
    [CF_Token_FILE]=""
    [CF_Zone_ID_FILE]=""
    [CF_Account_ID]=""
    [CF_Token]=""
    [CF_Zone_ID]=""
    [ACME_CERTS_PERMISSIONS]=""
    [ACME_CERTS_UID]=""
    [ACME_CERTS_GID]=""
    [ACME_INSTALL_CERT]="true"
    [ACME_INSTALL_CERT_DIR]="/certs"
    [ACME_INSTALL_CERT_UNIT_NAME]="false"
    [ACME_ISSUE_POST_HOOK_DIR]=""
    [ACME_ISSUE_POST_HOOK_DISABLE_PRE_DEFINED]="false"
    [ACME_ISSUE_PRE_HOOK_DIR]=""
    [ACME_ISSUE_PRE_HOOK_DISABLE_PRE_DEFINED]="false"
    [ACME_ISSUE_RENEW_HOOK_DIR]=""
    [ACME_ISSUE_RENEW_HOOK_DISABLE_PRE_DEFINED]="false"
    # [ACME_CONTAINER_RESTART]=""
    # [ACME_CONTAINER_NGINX_RELOAD]=""
)

# Verbose logger, prints only when __DEFAULT_ENV_VERBOSE=true
_default_log() {
    local verbose=${1:-$__DEFAULT_ENV_VERBOSE}
    if [ "${verbose}" = "true" ]; then
        echo "$2"
    fi
}

# Helper: get current value of a variable safely
_get_env() {
    local name="$1"
    printf '%s' "${!name-}"
}

# Automatically load values from *_FILE variables into corresponding variables
# Example: CF_Token_FILE=/run/secrets/cf_token => CF_Token=<file content>
# Only sets the target variable if it is currently empty
_resolve_file_backed_vars() {
    local verbose=${1:-$__DEFAULT_ENV_VERBOSE}

    for key in "${!default_values[@]}"; do
        if [[ "$key" == *_FILE ]]; then
            local file_var="$key"
            local target_var="${key%_FILE}"
            local file_path
            file_path="$(_get_env "$file_var")"

            if [ -n "$file_path" ] && [ -r "$file_path" ]; then
                local current_val
                current_val="$(_get_env "$target_var")"
                if [ -z "$current_val" ]; then
                    local loaded
                    loaded="$(<"$file_path")"
                    export "$target_var=$loaded"
                    _default_log "$verbose" "Loaded $target_var from $file_var ($file_path)"
                fi
            fi
        fi
    done
}

# Create a snapshot of current environment variables into *_DEFAULT
# Rule: if variable is empty/unset => use default_values, otherwise keep current value
env2default() {
    local verbose=${1:-$__DEFAULT_ENV_VERBOSE}
    _default_log "$verbose" "Snapshotting environment into *_DEFAULT ..."

    _resolve_file_backed_vars "$verbose"

    for key in "${!default_values[@]}"; do
        if [[ "$key" == *_FILE ]]; then
            continue
        fi

        local cur
        cur="$(_get_env "$key")"
        if [ -z "$cur" ]; then
            cur="${default_values[$key]}"
        fi

        export "${key}_DEFAULT=$cur"
        _default_log "$verbose" "export ${key}_DEFAULT=$(printf '%q' "$cur")"
    done
}

# Restore environment variables from *_DEFAULT snapshot
# If *_DEFAULT does not exist, fall back to default_values
default2env() {
    local verbose=${1:-$__DEFAULT_ENV_VERBOSE}
    _default_log "$verbose" "Restoring environment from *_DEFAULT ..."

    for key in "${!default_values[@]}"; do
        if [[ "$key" == *_FILE ]]; then
            continue
        fi

        local def_key="${key}_DEFAULT"
        local val
        val="$(_get_env "$def_key")"
        if [ -z "$val" ]; then
            val="${default_values[$key]}"
        fi

        export "$key=$val"
        _default_log "$verbose" "export $key=$(printf '%q' "$val")"
    done
}

# Apply defaults directly: if variable is empty/unset, assign default value
apply_defaults() {
    local verbose=${1:-$__DEFAULT_ENV_VERBOSE}
    _default_log "$verbose" "Applying defaults to missing/empty variables ..."

    _resolve_file_backed_vars "$verbose"

    for key in "${!default_values[@]}"; do
        if [[ "$key" == *_FILE ]]; then
            continue
        fi
        local cur
        cur="$(_get_env "$key")"
        if [ -z "$cur" ]; then
            export "$key=${default_values[$key]}"
            _default_log "$verbose" "export $key=$(printf '%q' "${default_values[$key]}")"
        fi
    done
}