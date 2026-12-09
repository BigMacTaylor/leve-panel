# ========================================================================================
#
#                                   Leve Panel
#                                  Menu Widget
#
# ========================================================================================

proc drawMenuImg*(w: Widget): bool {.nimcall.} =
  let iconSize = if p.iconSize > 24:
    p.iconSize - 4
  else:
    p.iconSize

  let padding = (p.size - iconSize) / 2
  var iconPath = getConfigDir() / "icons" / "menu.png"
  if not fileExists(iconPath):
    iconPath = "/usr/share/leve-panel/icons/menu.png"

  # Clear background before redraw
  clearBgImg(w)

  # Load Icon
  echo "Load icon: ", iconPath
  var icon =
    try: readImage(iconPath)
    except:
      echo "Error: Icon not found"
      notFoundIcon()

  # Remove whitespace 
  icon = icon.trimWhiteSpace()

  # Resize Icon
  let sizedIcon = icon.resize(iconSize, iconSize)
  w.img.draw(sizedIcon, translate(vec2(padding.float32, padding.float32)))

  return true
