# ========================================================================================
#
#                                   Leve Panel
#                                  Power Widget
#
# ========================================================================================

proc drawPowerImg*(w: Widget): bool {.nimcall.} =
  let iconSize = if p.iconSize > 24:
    p.iconSize - 6
  else:
    p.iconSize

  let padding = (p.size - iconSize) / 2
  var iconPath = getConfigDir() / "icons" / "power.png"
  if not fileExists(iconPath):
    iconPath = "/usr/share/leve-panel/icons/power.png"

  # Clear background before redraw
  clearBgImg(w)

  # Load Icon
  echo "Load icon: ", iconPath
  let icon =
    try: readImage(iconPath)
    except:
      echo "Error: Icon not found"
      notFoundIcon()

  # Resize Icon
  let sizedIcon = icon.resize(iconSize, iconSize)
  w.img.draw(sizedIcon, translate(vec2(padding.float32, padding.float32)))

  return true
