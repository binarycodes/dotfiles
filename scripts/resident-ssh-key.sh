#!/usr/bin/env bash

read -rp "Application: " application
read -rp "User: " user
read -rp "Comment: " comment

ssh-keygen -t ed25519-sk \
  -O resident \
  -O verify-required \
  -O "application=ssh:${application}" \
  -O "user=${user}" \
  -C "${comment}" \
  -f "$HOME/.ssh/id_${application}"
