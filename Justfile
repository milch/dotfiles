update-everything: update-nix update-brew

rebuild:
				sudo darwin-rebuild switch  --flake .

update-nix:
				nix flake update
				just rebuild

update-brew:
				brew update
				brew upgrade --no-ask

gc: gc-nix gc-brew gc-mise

gc-nix:
				sudo nix-collect-garbage --delete-older-than 90d

gc-brew:
				brew autoremove
				brew cleanup --prune=30

gc-mise:
				mise prune

preview-zap:
				nix eval --raw .#darwinConfigurations.Auri.config.homebrew.brewfile | HOMEBREW_NO_AUTO_UPDATE=1 brew bundle cleanup --zap --file=-

# Build and install the trackpad gesture helper
tiptap:
				./tiptap/install.sh

# Print recognized gestures without acting on them
tiptap-debug:
				~/Applications/TipTap.app/Contents/MacOS/tiptap --debug

# Record a guided set of touches for tuning the gesture helper
tiptap-record file="/tmp/tiptap-touches.csv":
				~/Applications/TipTap.app/Contents/MacOS/tiptap --record {{file}}

# The same, with a palm resting on the trackpad
tiptap-record-palm file="/tmp/tiptap-palm.csv":
				~/Applications/TipTap.app/Contents/MacOS/tiptap --record {{file}} --palm
