# ========================================================================================
#
#                                   Leve Panel
#                                 Battery Widget
#
# ========================================================================================

var batPercent = -2
var batPluggedIn = true
var batState = WidgetState.off

var batSysPath = ""
var acSysPath = ""
var sysfsPathsChecked = false

const powerSupplyDir = "/sys/class/power_supply"

# ----------------------------------------------------------------------------------------
#                               Hardware Interface Parsers
# ----------------------------------------------------------------------------------------

proc initPowerSupplyPaths() =
  ## Scans power supply directory for the primary battery and AC adapter
  if sysfsPathsChecked:
    return

  sysfsPathsChecked = true

  for bat in ["BAT0", "BAT1", "BAT2"]:
    let path = powerSupplyDir / bat
    if dirExists(path):
      batSysPath = path
      break

  for ac in ["AC", "AC0", "ADP0", "ADP1"]:
    let path = powerSupplyDir / ac
    if dirExists(path):
      acSysPath = path
      break

proc isAcOnline(): bool =
  if acSysPath == "" or not fileExists(acSysPath / "online"):
    return false
  try:
    return readFile(acSysPath / "online").strip() == "1"
  except Exception:
    return false

proc parseBatteryData(): tuple[percent: int, pluggedIn: bool] =
  ## Parses sysfs properties to grab capacity and AC power status
  result.percent = -1
  result.pluggedIn = false

  initPowerSupplyPaths()
  if batSysPath == "":
    return

  try:
    if fileExists(batSysPath / "capacity"):
      result.percent = clamp(readFile(batSysPath / "capacity").strip().parseInt(), 0, 100)

    if fileExists(batSysPath / "status"):
      let status = readFile(batSysPath / "status").strip().toLowerAscii()
      if status in ["charging", "full", "not charging"]:
        result.pluggedIn = true
      elif status == "unknown" and isAcOnline():
        result.pluggedIn = true

  except Exception as e:
    echo "Error reading battery status: ", e.msg

proc getBatteryState(percent: int): WidgetState =
  if percent <= 15:   return WidgetState.off     # Caution
  elif percent <= 40: return WidgetState.low     # ~30%
  elif percent <= 70: return WidgetState.med     # ~50%
  elif percent <= 95: return WidgetState.high    # ~70%
  else:               return WidgetState.special # ~100% / Full

proc getBatteryTT*(): string =
  let (percent, pluggedIn) = parseBatteryData()
  if percent < 0:
    return "Battery: Not detected" & $pluggedIn

  let statusStr =
    if not pluggedIn: "Discharging"
    elif percent > 95: "Charged"
    else:                "Charging"

  return &"Battery Status: {statusStr}\nCapacity: {percent}%"

# ----------------------------------------------------------------------------------------
#                                    Draw Image
# ----------------------------------------------------------------------------------------

proc batTextImg*(w: Widget): bool {.nimcall.} =
  ## Draws the widget text and returns true, false if no redraw required.
  let (percent, pluggedIn) = parseBatteryData()

  if (percent == batPercent) and (pluggedIn == batPluggedIn) and (w.img != nil):
    return false

  batPercent = percent
  batPluggedIn = pluggedIn

  # Clear background before redraw
  clearBgImg(w)

  let displayVal =
    if percent < 0:      "N/A"
    elif not pluggedIn: "\xA0\xA0" & $percent & "%"
    elif percent > 95: "Full"
    else:                "Chrg"

  let text = "BAT\n" & displayVal
  font.size = 14
  font.paint.color = color(1, 1, 1)

  # Center text both horizontally and vertically
  let layout = font.typeset(
    text,
    bounds = vec2(w.img.width.float, w.img.height.float),
    hAlign = CenterAlign,
    vAlign = MiddleAlign
  )
  w.img.fillText(layout, translate(vec2(0, 0)))

  return true

proc batIconImg*(w: Widget): bool {.nimcall.} =
  ## Draws the widget image and returns true, false if no redraw required.
  let (percent, pluggedIn) = parseBatteryData()
  let currentState = getBatteryState(percent)

  if (currentState == batState) and (pluggedIn == batPluggedIn) and (w.img != nil):
    return false

  batPluggedIn = pluggedIn
  batState = currentState

  # Clear background before redraw
  clearBgImg(w)

  let iconSize =
    if p.iconSize > 24: p.iconSize - 4
    else: p.iconSize

  let padding = (p.size - iconSize) / 2
  let powerType = if pluggedIn: "ac" else: "battery"
  let iconPath = getStateIconPath(powerType, currentState)
  let sizedIcon = getCachedIcon(iconPath, iconSize)

  w.img.draw(sizedIcon, translate(vec2(padding.float32, padding.float32)))

  return true
