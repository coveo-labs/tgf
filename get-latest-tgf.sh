#!/usr/bin/env bash

DEFAULT_INSTALL_DIR=/usr/local/bin
TGF=${TGF_PATH:=${DEFAULT_INSTALL_DIR}}/tgf

# JFrog Artifactory configuration
JFROG_REPO="${TGF_JFROG_REPO:-devtooling-tgf-prod}"

# Verify jf CLI is available (required for authenticated access to JFrog)
if ! command -v jf &> /dev/null; then
  echo "Error: The 'jf' CLI is required for authenticated access to JFrog Artifactory."
  echo "Consult our JFrog documentation https://devportal.dep.cloud.coveo.com/docs/default/component/jfrog/usage-guide/getting-started/ to get started."
  exit 1
fi

if [ ! -d "${TGF_PATH}" ]; then
  echo "creating ${TGF_PATH} directory..."
  mkdir -p "${TGF_PATH}"
fi

if [ ! -w "${TGF_PATH}" ]; then
  if [ "${TGF_PATH}" == "${DEFAULT_INSTALL_DIR}" ]; then
    # This is a system directory.  It's not a good idea to try to make it writeable.
    echo "System installation directory ${TGF_PATH} is not writeable."
    if [[ "$OSTYPE" == "darwin"* && "${TGF_PATH}" == "${DEFAULT_INSTALL_DIR}" ]]; then
        # Mac OSX
        echo "Since MacOS Ventura (13.X), $TGF_PATH is owned by 'root'."
        echo "You can fix this by either"
        echo "  1. Running 'sudo chown -R $(id -un):$(id -gn) $TGF_PATH'."
        echo "  2. Setting the TGF_PATH (GitHub action's parameter 'tgf-path') variable to an alternate, writable directory."
        exit 1
    fi
    echo "Please set the TGF_PATH (GitHub action's parameter 'tgf-path') environment variable to install to an alternate, writeable directory."
    exit 1
  fi


  if ! chmod ugo+w "${TGF_PATH}"; then
    echo "Cannot make installation directory ${TGF_PATH} writeable."
    echo "Please set the TGF_PATH (GitHub action's parameter 'tgf-path') environment variable to install to an alternate, writeable directory."
    exit 1
  fi
fi

get_local_tgf_version () {
    # The sed regex extracts for example 1.23.2 from "tgf v1.23.2", so as to be comparable to get_latest_tgf_version()
    [ -r "${TGF}" ] && TGF_LOCAL_VERSION=$(${TGF} --help-tgf | grep 'VERSION: ' | sed 's/VERSION: //')
}

get_latest_tgf_version () {
    # Query the JFrog folder property to get the latest version
    TGF_LATEST_VERSION="$(
        jf rt curl --silent "/api/storage/${JFROG_REPO}-local/tgf?properties=latest.version" 2>/dev/null \
            | grep -o '"latest.version" *: *\[ *"[^"]*"' \
            | sed 's/.*"\([^"]*\)"$/\1/'
    )"

    if [ -z "$TGF_LATEST_VERSION" ]
    then
        echo "Could not obtain tgf latest version from JFrog (${JFROG_REPO}/tgf property: latest.version)"
        exit 1
    fi
}

script_end () {
    echo 'Done.'
    ${TGF} --current-version
    exit 0
}

install_latest_tgf () {
    if [[ $(uname -s) == Linux ]]
    then
        LINUX_ARCH=$(uname -m)
        echo 'Installing latest tgf for Linux with arch '$LINUX_ARCH' in' $TGF_PATH '...'
        ASSET_NAME=$([ "$LINUX_ARCH" == "x86_64" ] && echo "tgf_${TGF_LATEST_VERSION}_linux_64-bits.zip" || echo "tgf_${TGF_LATEST_VERSION}_linux_arm64.zip")
        jf rt dl "${JFROG_REPO}-local/tgf/${TGF_LATEST_VERSION}/${ASSET_NAME}" --flat && \
            unzip -o "${ASSET_NAME}" -d "${TGF_PATH}" && rm -f "${ASSET_NAME}" && chmod 0755 "${TGF}" && script_end
    elif [[ $(uname -s) == Darwin ]]
    then
        OSX_ARCH=$(uname -m)
        echo 'Installing latest tgf for OSX with arch '$OSX_ARCH' in' $TGF_PATH '...'
        ASSET_NAME=$([ "$OSX_ARCH" == "arm64" ] && echo "tgf_${TGF_LATEST_VERSION}_macOS_arm64.zip" || echo "tgf_${TGF_LATEST_VERSION}_macOS_64-bits.zip")
        jf rt dl "${JFROG_REPO}-local/tgf/${TGF_LATEST_VERSION}/${ASSET_NAME}" --flat && \
            bsdtar -xf "${ASSET_NAME}" -C "${TGF_PATH}" && rm -f "${ASSET_NAME}" && chmod 0755 "${TGF}" && script_end
    else
        echo 'OS not supported.'
        exit 1
    fi
}

get_local_tgf_version
get_latest_tgf_version

echo '- tgf version (local) :' "${TGF_LOCAL_VERSION}"
echo '- tgf version (latest):' "${TGF_LATEST_VERSION}"

if [[ "${TGF_LOCAL_VERSION}" == "${TGF_LATEST_VERSION}" ]]
then
    echo 'Local version is up to date.'
else
    install_latest_tgf
fi
