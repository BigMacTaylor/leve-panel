# ========================================================================================
#
#                                   Leve Panel
#                                   Favorites
#
# ========================================================================================

import std/tables

var iconCache: Table[string, Image] = initTable[string, Image]()

proc notFoundIcon(): Image =
  let icon = newImage(p.size, p.size)
  let text = "Icon not found"
  font.size = 15
  font.paint.color = color(1, 1, 1) # White

  # Center text both horizontally and vertically
  let layout = font.typeset(
    text,
    bounds = vec2(icon.width.float, icon.height.float),
    hAlign = CenterAlign,  # Horizontal: Left, Center, Right
    vAlign = MiddleAlign   # Vertical: Top, Middle, Bottom
  )
  icon.fillText(layout, translate(vec2(0, 0)))

  return icon

proc trimWhiteSpace(i: Image): Image =
  let image = i

  # Find bounds
  var minX = image.width
  var minY = image.height
  var maxX = 0
  var maxY = 0
  var foundContent = false

  for y in 0 ..< image.height:
    for x in 0 ..< image.width:
      let color = image[x, y]
      # Check if pixel is not white (assuming 255,255,255)
      if color.r > 1 or color.g > 1 or color.b > 1:
        foundContent = true
        if x < minX:
          minX = x
        if x > maxX:
          maxX = x
        if y < minY:
          minY = y
        if y > maxY:
          maxY = y

  # Crop the image
  if foundContent:
    let
      width = maxX - minX + 1
      height = maxY - minY + 1
      cropped = image.subImage(minX, minY, width, height)
    return cropped
  else:
    return i

proc getStateIconPath(subsystem: string, state: WidgetState): string =
  ## Returns the absolute file path for an icon based on the subsystem and its structural WidgetState.
  var iconName: string

  case subsystem.toLowerAscii()
  of "volume":
    case state
    of WidgetState.off:     iconName = "audio-volume-muted-symbolic.png"
    of WidgetState.low:     iconName = "audio-volume-low-symbolic.png"
    of WidgetState.med:     iconName = "audio-volume-medium-symbolic.png"
    of WidgetState.high:    iconName = "audio-volume-high-symbolic.png"
    of WidgetState.special: iconName = "audio-volume-high-symbolic.png" # Fallback if ever triggered

  of "wifi":
    case state
    of WidgetState.off:     iconName = "network-offline-symbolic.png"
    of WidgetState.low:     iconName = "network-wireless-signal-weak-symbolic.png" # Or ok-symbolic
    of WidgetState.med:     iconName = "network-wireless-signal-ok-symbolic.png"
    of WidgetState.high:    iconName = "network-wireless-signal-good-symbolic.png"
    of WidgetState.special: iconName = "network-wired-symbolic.png"

  of "ethernet":
    case state
    of WidgetState.off:     iconName = "network-offline-symbolic.png"
    of WidgetState.low:     iconName = "network-wireless-signal-weak-symbolic.png" # Or ok-symbolic
    of WidgetState.med:     iconName = "network-wireless-signal-good-symbolic.png"
    of WidgetState.high:    iconName = "network-wireless-signal-excellent-symbolic.png"
    of WidgetState.special: iconName = "network-wired-symbolic.png" # Useful placeholder for ethernet override

  of "battery":
    case state
    of WidgetState.off:     iconName = "battery-caution-symbolic.png" # Caution
    of WidgetState.low:     iconName = "battery-level-30-symbolic.png"
    of WidgetState.med:     iconName = "battery-level-60-symbolic.png"
    of WidgetState.high:    iconName = "battery-level-80-symbolic.png"
    of WidgetState.special: iconName = "battery-level-100-symbolic.png" # Full

  of "ac":
    case state
    of WidgetState.off:     iconName = "battery-level-0-charging-symbolic.png" # Caution
    of WidgetState.low:     iconName = "battery-level-30-charging-symbolic.png"
    of WidgetState.med:     iconName = "battery-level-60-charging-symbolic.png"
    of WidgetState.high:    iconName = "battery-level-80-charging-symbolic.png"
    of WidgetState.special: iconName = "battery-level-100-charged-symbolic.png"# Done charging

  else:
    iconName = "image-missing-symbolic.png" # Generic fallback asset

  # Match your existing project path resolution logic
  result = getConfigDir() / "icons" / iconName
  if not fileExists(result):
    result = "/usr/share/leve-panel/icons" / iconName
#[
proc exec(data: PanelItem) =
  var cmd = data.exec

  # Trim '%' and everything afterwards
  if '%' in cmd:
    cmd = cmd.split('%')[0]

  if not data.terminal:
    discard execShellCmd(cmd & " &")
    return

  # If terminal
  let terminal = getEnv("TERMINAL")
  if terminal != "":
    cmd = terminal & "-e " & cmd
  elif fileExists("/etc/alternatives/x-terminal-emulator"):
    cmd = "/etc/alternatives/x-terminal-emulator -e " & cmd
  else:
    cmd = "foot " & cmd

  discard execShellCmd(cmd & " &")
]#

proc getCachedIcon(path: string, targetSize: int32): Image =
  ## Efficiently looks up and loads resized images completely out of memory
  let cacheKey = path & "_" & $targetSize
  if iconCache.hasKey(cacheKey):
    return iconCache[cacheKey]
    
  # If not cached yet, load it once, resize it, and save it
  let loaded = try: 
    readImage(path) 
  except Exception: 
    notFoundIcon()

  let resized = loaded.resize(targetSize, targetSize)
  iconCache[cacheKey] = resized

  return resized

proc drawFavImg*(w: Widget, iconPath: string): bool {.nimcall.} =
  let padding = (p.size - p.iconSize) / 2

  # Clear background before redraw
  clearBgImg(w)

  # Load Icon
  var icon: Image
  if iconPath.endsWith(".png"):
    echo "Load icon: ", iconPath
    icon = try:
      readImage(iconPath)
    except:
      echo "Error: Icon not found"
      notFoundIcon()
  elif iconPath.endsWith(".svg"):
    echo "Load icon: ", iconPath
    echo "svg block"
    icon = try:
      readImage(iconPath)
    except:
      echo "Error: Icon not found"
      notFoundIcon()

    w.img.draw(
      icon,
      translate(vec2(100, 100)) * scale(vec2(0.2, 0.2)) * translate(vec2(-450, -450)),
    )
  else:
    echo "Error: Icon not found"
    icon = notFoundIcon()

  # Remove whitespace 
  icon = icon.trimWhiteSpace()

  # Resize Icon
  let sizedIcon = icon.resize(p.iconSize, p.iconSize)
  w.img.draw(sizedIcon, translate(vec2(padding.float32, padding.float32)))

  return true
