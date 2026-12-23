{
  config,
  pkgs,
  lib,
  ...
}:

{
  nixpkgs.config.allowUnfreePredicate =
    pkg:
    builtins.elem (lib.getName pkg) [
      "rtk"
    ];
  environment.systemPackages = with pkgs; [
    aria2
    atuin
    awscli2
    bat
    bazelisk
    clang-tools
    cmake
    delta
    dust
    eslint_d
    eternal-terminal
    eza
    fastfetch
    fd
    fswatch
    fzf
    git
    git-absorb
    go
    harper
    htop
    httpie
    hyperfine
    ijq
    jq
    lazygit
    lua-language-server
    markdownlint-cli
    mise
    neovide
    neovim
    nil
    nixfmt
    pam-reattach
    parallel
    pkgs.home-manager
    prettierd
    rename
    ripgrep
    rsync
    rtk
    rubocop
    rust-analyzer
    rustup
    shellcheck
    shfmt
    solargraph
    starpls
    starship
    stylua
    swiftformat
    swiftlint
    tailwindcss-language-server
    tealdeer
    tectonic
    tmux
    tree
    tree-sitter
    unison
    uv
    vscode-extensions.vadimcn.vscode-lldb.adapter
    vscode-langservers-extracted
    vtsls
    wget
    xcodegen
    yamllint
    zig
    zls
    zoxide
  ];

  environment.shells = [ pkgs.fish ];
  programs.fish.enable = true;
  programs.zsh.enable = true;

  system.stateVersion = 5;

  nix = {
    enable = true;
    gc = {
      automatic = true;
      interval = {
        Weekday = 0;
        Hour = 3;
        Minute = 15;
      };
      options = "--delete-older-than 30d";
    };
    settings.experimental-features = "nix-command flakes";
  };

  environment.userLaunchAgents = {
    "syncUserPreferences.plist" = {
      enable = true;
      text = ''
        <?xml version="1.0" encoding="UTF-8"?>
        <!DOCTYPE plist PUBLIC "-//Apple Computer//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
        <plist version="1.0">
          <dict>
            <key>Label</key>
            <string>unison.user-pref-sync</string>
            <key>ProgramArguments</key>
            <array>
              <string>${pkgs.unison}/bin/unison</string>
              <string>-ui</string>
              <string>text</string>
              <string>sync-user-prefs</string>
            </array>
            <key>RunAtLoad</key>
            <true/>
            <key>StartInterval</key>
            <integer>86400</integer>
            <key>StandardOutPath</key>
            <string>/tmp/user-pref-sync.log</string>
            <key>StandardErrorPath</key>
            <string>/tmp/user-pref-sync-err.log</string>
          </dict>
        </plist>
      '';
    };
    # Trackpad gestures, built separately with `just tiptap`
    "dotfiles.tiptap.plist" = {
      enable = true;
      text = ''
        <?xml version="1.0" encoding="UTF-8"?>
        <!DOCTYPE plist PUBLIC "-//Apple Computer//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
        <plist version="1.0">
          <dict>
            <key>Label</key>
            <string>dotfiles.tiptap</string>
            <key>ProgramArguments</key>
            <array>
              <string>/Users/${config.system.primaryUser}/Applications/TipTap.app/Contents/MacOS/tiptap</string>
            </array>
            <key>RunAtLoad</key>
            <true/>
            <key>KeepAlive</key>
            <dict>
              <key>SuccessfulExit</key>
              <false/>
            </dict>
            <key>ProcessType</key>
            <string>Interactive</string>
            <key>StandardErrorPath</key>
            <string>/tmp/tiptap.log</string>
          </dict>
        </plist>
      '';
    };
  };

  system.defaults.NSGlobalDomain = {
    AppleInterfaceStyleSwitchesAutomatically = true;
    AppleICUForce24HourTime = true;
    AppleMeasurementUnits = "Centimeters";
    AppleMetricUnits = 1;
    AppleTemperatureUnit = "Celsius";
    AppleShowAllExtensions = true;
    NSWindowShouldDragOnGesture = true;
    InitialKeyRepeat = 15;
    KeyRepeat = 1;
    "com.apple.trackpad.scaling" = 3.0;
  };

  system.defaults.menuExtraClock = {
    Show24Hour = true;
    ShowDayOfWeek = false;
  };

  system.defaults.spaces.spans-displays = false;

  system.defaults.CustomUserPreferences = {
    "NSGlobalDomain" = {
      NSUserKeyEquivalents = {
        "Duplicate Tab" = "@$d";
      };
    };
    "com.apple.dock" = {
      "expose-group-apps" = 1;
    };
    "com.apple.Safari" = {
      ShowOverlayStatusBar = 1;
      AlwaysRestoreSessionAtLaunch = 1;
      CloseTabsAutomatically = 1;
      EnableNarrowTabs = 1;
      NSUserKeyEquivalents = {
        "Copy Current Safari URL" = "@$c";
        "Summarize Current Page" = "@$s";
      };
    };
    "com.apple.Spotlight" = {
      "NSStatusItem Visible Item-0" = 0;
    };
    "com.apple.controlcenter" = {
      "NSStatusItem Visible NowPlaying" = 1;
      "NSStatusItem Visible Sound" = 1;
    };
  };
  system.defaults.dock = {
    expose-group-apps = true;
    wvous-br-corner = 1;
    wvous-bl-corner = 1;
    wvous-tl-corner = 1;
    wvous-tr-corner = 1;
  };

  homebrew = {
    enable = true;
    onActivation.autoUpdate = false;
    onActivation.upgrade = false;
    onActivation.cleanup = "zap";
    taps = [
      "cormacrelf/tap"
    ];
    brews = [
      "coreutils"
      {
        name = "cormacrelf/tap/dark-notify";
        trusted = true;
      }
      "libomp" # Dependency for codediff
      "libyaml" # Dependency for ruby-build (mise)
      "mole"
      "ncurses"
      "xcode-build-server"
      "xcodes"
    ];
    masApps = {
      "Amphetamine" = 937984704;
      "Daisy Disk" = 411643860;
      "Patterns" = 429449079;
      "Things 3" = 904280696;
      "Telegram" = 747648890;
    };
    casks = [
      "1password-cli"
      "1password"
      "alfred"
      "apparency"
      "arq"
      "codex"
      "dash"
      "fantastical"
      "font-fira-code-nerd-font"
      "font-sf-mono"
      "font-sf-pro"
      "ghostty"
      "handy"
      "homerow"
      {
        name = "milch/mistty/mistty";
        trusted = true;
      }
      "istat-menus"
      "karabiner-elements"
      "obsidian"
      "omniwm"
      "plexamp"
      "provisionql"
      "rocket"
      "sf-symbols"
      "slack"
      "suspicious-package"
      "thaw@beta"
      "thingsmacsandboxhelper"
      "zen"
    ];
  };

  security.pam.services.sudo_local = {
    enable = true;
    reattach = true;
    touchIdAuth = true;
    watchIdAuth = true;
  };
}
