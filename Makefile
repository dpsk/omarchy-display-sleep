PLUGIN_ID := dpsk.display-sleep
PLUGIN_DIR := $(HOME)/.config/omarchy/plugins/$(PLUGIN_ID)
QMLLINT := $(firstword $(wildcard /usr/lib/qt6/bin/qmllint) $(shell command -v qmllint 2>/dev/null))

.PHONY: lint validate check dev

lint:
	@if [ -n "$(QMLLINT)" ]; then $(QMLLINT) *.qml; else echo "qmllint not found, skipping"; fi

validate:
	omarchy-plugin-validate .

check: lint validate

# Copy the working tree over an installed copy, then run `omarchy restart shell`.
dev:
	@test -d "$(PLUGIN_DIR)" || { echo "Install first: omarchy plugin add $(CURDIR) --enable"; exit 1; }
	rsync -a --delete --exclude .git ./ "$(PLUGIN_DIR)/"
