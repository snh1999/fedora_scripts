#!/bin/bash

# ==============================
# 🚨 Root Privilege Check
# ==============================
if [ "$EUID" -ne 0 ]; then
    echo "Please run this script with sudo"
    exit 1
fi


sudo dnf install kmodtool akmods mokutil openssl
sudo kmodgenca -a
sudo mokutil --import /etc/pki/akmods/certs/public_key.der


