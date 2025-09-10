#!/bin/bash

pipx ensurepath
pipx install gnome-extensions-cli --system-site-packages

# Turn off default Ubuntu extensions
gnome-extensions disable apps-menu@gnome-shell-extensions.gcampax.github.com
gnome-extensions disable background-logo@fedorahosted.org

# Install new extensions
gext install just-perfection-desktop@just-perfection
gext install blur-my-shell@aunetx
gext install space-bar@luchrioh
gext install AlphabeticalAppGrid@stuarthayhurst
gext install dash-to-panel@jderose9.github.com
gext install gsconnect@andyholmes.github.io
gext install internetSpeedMeter@alshakib.dev
gext install space-bar@luchrioh
gext install clipboard-indicator@tudmotu.com

pipx uninstall gnome-extensions-cli
