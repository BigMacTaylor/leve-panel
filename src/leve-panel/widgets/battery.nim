# ========================================================================================
#
#                                   Leve Panel
#                                 Battery Widget
#
# ========================================================================================

import std/[strutils, os, strformat]

var batPercent = -1
var batCharging = false
var batState = WidgetState.off

# ----------------------------------------------------------------------------------------
#                               Hardware Interface Parsers
# ----------------------------------------------------------------------------------------

proc getBatteryPath(): string =
  ## Scans for the primary system battery identifier (typically BAT0 or BAT1)
  for bat in ["BAT0", "BAT1", "BAT2"]:
    let path = "/sys/class/power_supply" / bat
    if dirExists(path): return path
  return ""

proc parseBatteryData(): tuple[percent: int, charging: bool] =
  ## Parses sysfs properties to grab capacity and power status
  result.percent = 0
  result.charging = false
  
  let batPath = getBatteryPath()
  if batPath == "": return

  try:
    if fileExists(batPath / "capacity"):
      result.percent = readFile(batPath / "capacity").strip().parseInt()
    
    if fileExists(batPath / "status"):
      let status = readFile(batPath / "status").strip().toLowerAscii()
      if status == "charging" or status == "full":
        result.charging = true
  except Exception as e:
    echo "Error reading battery metrics: ", e.msg

proc getBatteryState(percent: int, charging: bool): WidgetState =
  if charging: return WidgetState.special
  if percent <= 15: return WidgetState.off      # Critical / Warning
  elif percent <= 40: return WidgetState.low
  elif percent <= 80: return WidgetState.med
  else: return WidgetState.high

proc getBatteryTT*(): string =
  let (percent, charging) = parseBatteryData()
  let statusStr = if charging: "Charging" else: "Discharging"
  return &"Battery Status: {statusStr}\nCapacity: {percent}%"

# ----------------------------------------------------------------------------------------
#                                    Draw Image
# ----------------------------------------------------------------------------------------

proc batTextImg*(w: Widget): bool {.nimcall.} =
  ## Draws the widget text and returns true, false if no redraw required.
  let (percent, charging) = parseBatteryData()
  
  if percent == batPercent and charging == batCharging and w.img != nil:
    return false

  batPercent = percent
  batCharging = charging
  batState = getBatteryState(percent, charging)

  # Clear background before redraw
  clearBgImg(w)

  let text = "BAT\n" & "\xA0\xA0" & $percent & "%"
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
  let (percent, charging) = parseBatteryData()
  let currentState = getBatteryState(percent, charging)

  if currentState == batState and w.img != nil:
    return false

  batPercent = percent
  batCharging = charging
  batState = currentState

  # Clear background before redraw
  clearBgImg(w)

  # Default high-fidelity symbolic layout mode
  let iconSize = if p.iconSize > 24: p.iconSize - 4 else: p.iconSize
  let padding = (p.size - iconSize) / 2
  let iconPath = getStateIconPath("battery", currentState)
  let sizedIcon = getCachedIcon(iconPath, iconSize)

  w.img.draw(sizedIcon, translate(vec2(padding.float32, padding.float32)))

  return true
