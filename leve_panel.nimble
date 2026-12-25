# Package
version       = "1.1.0"
author        = "Mac Taylor"
description   = "Lightweight panel for Sway / Wayland."
license       = "GPL-3.0-only"
srcDir        = "src"
binDir        = "bin"
bin           = @["leve_panel=leve-panel"]

# Dependencies
requires "nim >= 2.2.0"
requires "https://github.com/nim-windowing/nayland.git"
requires "parsetoml"
requires "pixie"

# Foreign Dependencies
foreignDeps  = @["pkg-config", "libwayland-dev", "pulseaudio-utils", "fontconfig"]

task release, "Build release binary":
  exec "nim c -d:release -o:bin/leve-panel src/leve_panel.nim"
