#!/bin/bash

# Proper error handling
set -eu

# Re-apply exported host Git configuration
# https://github.com/microsoft/vscode-remote-release/issues/2084
conf=.gitconfig.global
if [ -f "$conf" ]; then
  while IFS='=' read -r key value; do
    case "$key" in
    commit.gpgsign | url.* | user.*)
      echo "Setting Git config ${key}=${value}"
      git config --global "$key" "$value"
      ;;
    esac
  done < "$conf"
  rm -f "$conf"
fi

# Offer the commit signing key first for SSH authentication, rather than the
# forwarded agent's first key (the agent's other keys are still tried after
# it, e.g. for GitHub Enterprise remotes that use another key)
key=$(git config --global --get user.signingkey || true)
key=${key#key::}
case "$key" in
ssh-* | ecdsa-* | sk-*)
  mkdir -p ~/.ssh
  echo "$key" > ~/.ssh/signing-key.pub
  echo "Setting Git config core.sshCommand=ssh -i ~/.ssh/signing-key.pub"
  git config --global core.sshCommand "ssh -i ~/.ssh/signing-key.pub"
  ;;
esac

# Set working directory as safe to avoid Git "dubious ownership" error
echo "Adding \"$(pwd)\" as Git safe directory"
git config --global --add safe.directory "$(pwd)"
