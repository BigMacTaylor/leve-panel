# ========================================================================================
#
#                                   Leve Panel
#                                   CPU Widget
#
# ========================================================================================

type CpuTime = object
  user, nice, system, idle, iowait, irq, softirq, steal: int

var cpuTime: CpuTime
var cpuText = ""

proc getCpuTime(): CpuTime =
  # Reads the first line of /proc/stat
  let file = open("/proc/stat")
  defer: file.close()
  let firstLine = file.readLine()

  # The first line starts with "cpu " followed by the metrics
  let fields = firstLine.splitWhitespace()
  if fields.len < 9 or fields[0] != "cpu": return

  result.user    = parseInt(fields[1])
  result.nice    = parseInt(fields[2])
  result.system  = parseInt(fields[3])
  result.idle    = parseInt(fields[4])
  result.iowait  = parseInt(fields[5])
  result.irq     = parseInt(fields[6])
  result.softirq = parseInt(fields[7])
  result.steal   = parseInt(fields[8])

proc calculateCpuPercent(t1, t2: CpuTime): float =
  # Calculate totals
  let prevIdle = t1.idle + t1.iowait
  let idle = t2.idle + t2.iowait

  let prevNonIdle = t1.user + t1.nice + t1.system + t1.irq + t1.softirq + t1.steal
  let nonIdle = t2.user + t2.nice + t2.system + t2.irq + t2.softirq + t2.steal

  let prevTotal = prevIdle + prevNonIdle
  let total = idle + nonIdle

  # Diffs
  let totalDiff = total - prevTotal
  let idleDiff = idle - prevIdle

  if totalDiff == 0: return 0.0
  
  # Percentage formula
  result = (totalDiff - idleDiff).float / totalDiff.float * 100.0

# Callback function to update the label
proc getCpuText(): string =
  var usage: float
  try:
    let t1 = cpuTime
    let t2 = getCpuTime()
    cpuTime = t2

    usage = calculateCpuPercent(t1, t2)
    debug "CPU Usage: ", usage.formatFloat(ffDecimal, 2), "%"
  except Exception as e:
    echo "Error: ", e.msg

  let num = usage.toInt()

  return "CPU\n" & "\xA0\xA0" & $num & "%"

proc drawCpuImg*(w: Widget): bool {.nimcall.} =
  let text = getCpuText()
  if text == cpuText: return false
  cpuText = text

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
