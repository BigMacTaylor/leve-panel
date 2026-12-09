# ========================================================================================
#
#                                   Leve Panel
#                                   Mem Widget
#
# ========================================================================================

type MemStats = object
  totalKb, availableKb: int
  usedPercent: float

var memText = ""

proc getMemoryStats(): MemStats =
  # Parse /proc/meminfo to extract total and available RAM
  let lines = readFile("/proc/meminfo").splitLines()
  
  for line in lines:
    let fields = line.splitWhitespace()
    if fields.len >= 2:
      if fields[0] == "MemTotal:":
        result.totalKb = parseInt(fields[1])
      elif fields[0] == "MemAvailable:":
        result.availableKb = parseInt(fields[1])
        
  if result.totalKb > 0:
    let usedKb = result.totalKb - result.availableKb
    result.usedPercent = (usedKb.float / result.totalKb.float) * 100.0
  else:
    raise newException(ValueError, "Failed to parse /proc/meminfo metrics")

proc getMemText(): string =
  var mem: MemStats
  try:
    mem = getMemoryStats()
    debug "RAM Usage: ", mem.usedPercent.formatFloat(ffDecimal, 2), "%"
  except Exception as e:
    echo "Error: ", e.msg

  let num = mem.usedPercent.toInt()

  return "Mem\n" & "\xA0\xA0" & $num & "%"

proc drawMemImg*(w: Widget): bool {.nimcall.} =
  let text = getMemText()
  if text == memText: return false
  memText = text

  # Clear background before redraw
  clearBgImg(w)

  font.size = 14
  font.paint.color = color(1, 1, 1) # White

  # Center text both horizontally and vertically
  let layout = font.typeset(
    text,
    bounds = vec2(w.img.width.float, w.img.height.float),
    hAlign = CenterAlign,  # Horizontal: Left, Center, Right
    vAlign = MiddleAlign   # Vertical: Top, Middle, Bottom
  )

  # Draw the text within the specified bounds, centered
  w.img.fillText(layout, translate(vec2(0, 0)))

  return true
