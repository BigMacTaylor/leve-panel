# ========================================================================================
#
#                                   Leve Panel
#                                 Network Widget
#
# ========================================================================================

import std/strformat
import std/[nativesockets, posix]
import std/[net, strutils]

type
  NetBytes = object
    rx, tx: int64

var lastNetBytes*: NetBytes
var totalNetBytes*: NetBytes
var lastNetSpeed*: NetBytes
var currentNetStyle: WidgetStyle
var networkState = WidgetState.off

# ----------------------------------------------------------------------------------------
#                               Hardware Interface Parsers
# ----------------------------------------------------------------------------------------

proc getLocalIP(interfaceName: string): string =
  ## Idiomatic Nim native approach to fetch the system's active routing IP
  if interfaceName == "disconnected" or interfaceName == "lo": 
    return "No IP"
  
  try:
    # Native Nim tool that determines the active local out-facing IPv4 address
    result = $getPrimaryIPAddr()
  except Exception as e:
    echo "Error querying native network state: ", e.msg
    result = "No IP"

proc getActiveInterfaceName(): string =
  ## Isolates the actual system device handles (e.g. wlan0, eth0, enp3s0)
  try:
    let lines = readFile("/proc/net/dev").splitLines()
    for line in lines:
      let parts = line.splitWhitespace()
      if parts.len > 1 and parts[0].contains(':'):
        let iface = parts[0].split(':')[0]
        if iface == "lo": continue
        if parseBiggestInt(parts[1]) > 0:
          return iface
  except: discard
  return "disconnected"

proc getSystemNetBytes(): NetBytes =
  try:
    let lines = readFile("/proc/net/dev").splitLines()
    for line in lines:
      let parts = line.splitWhitespace()
      if parts.len > 9 and parts[0].contains(':'):
        let interfaceName = parts[0].split(':')[0]
        if interfaceName == "lo": continue
        
        let rx = parseBiggestInt(parts[1])
        let tx = parseBiggestInt(parts[9])
        
        if rx > 0 or tx > 0:
          result.rx += rx
          result.tx += tx
  except Exception as e:
    echo "Error parsing network stats: ", e.msg

proc getWifiSignalStrength(): int =
  ## Parses /proc/net/wireless to extract link quality (0 to 100 scale or dBm equivalents)
  result = -1
  try:
    if fileExists("/proc/net/wireless"):
      let lines = readFile("/proc/net/wireless").splitLines()
      for line in lines:
        let parts = line.splitWhitespace()
        # Quality values typically start on lines with an index 2 profile interface mapping
        if parts.len > 2 and parts[0].contains(':'):
          # Extract Link Quality (usually column index 2)
          # Many drivers represent quality dynamically from 0 to 70 or 100
          let qualityStr = parts[2].strip(chars = {'.'})
          let qual = parseInt(qualityStr)
          return qual
  except Exception as e:
    echo "Error parsing /proc/net/wireless: ", e.msg

proc getActiveInterfaceType(): string =
  try:
    let lines = readFile("/proc/net/dev").splitLines()
    for line in lines:
      let parts = line.splitWhitespace()
      if parts.len > 1 and parts[0].contains(':'):
        let interfaceName = parts[0].split(':')[0]
        if interfaceName == "lo": continue
        if parseBiggestInt(parts[1]) > 0:
          if interfaceName.startsWith("w"): return "wifi"
          if interfaceName.startsWith("e") or interfaceName.startsWith("en"): return "ethernet"
  except: discard
  return "disconnected"






proc getNetworkState(quality: int, netType: string): WidgetState =
  if netType == "ethernet": return WidgetState.special
  if quality == -1 or netType == "disconnected": return WidgetState.off
  elif quality < 25: return WidgetState.low
  elif quality < 50: return WidgetState.med
  else:              return WidgetState.high

proc formatNetData(bytes: int64): string =
  let fBytes = bytes.float64
  if fBytes < 1024.0: return &"{bytes} B"
  elif fBytes < 1048576.0: return &"{(fBytes / 1024.0):.2f} MiB"
  elif fBytes < 1073741824.0: return &"{(fBytes / 1048576.0):.2f} MiB"
  else: return &"{(fBytes / 1073741824.0):.2f} GiB"





proc formatNetSpeed(bytes: int64): string =
  if bytes < 1024:
    return &"{int(bytes)} B"

  let kib = bytes.float64 / 1024.0
  if kib < 1024:
    if kib >= 100.0: return &"{int(kib)} K"
    else: return &"{kib:.1f} K"

  let mib = kib / 1024.0
  if mib >= 100.0: return &"{int(mib)} M"
  else: return &"{mib:.1f} M"









proc getNetSpeed(): NetBytes =
  try:
    let current = getSystemNetBytes()
    totalNetBytes = current
    
    if lastNetBytes.rx > 0 and lastNetBytes.tx > 0:
      let rxDiff = current.rx - lastNetBytes.rx
      let txDiff = current.tx - lastNetBytes.tx
      result.rx = rxDiff div 2
      result.tx = txDiff div 2
    
    lastNetBytes = current
  except Exception as e:
    echo "Error processing speed text: ", e.msg





proc getNetworkTT(): string =
  let speed = getNetSpeed()

  # Dynamic Hardware Info Lookups
  let ifaceName = getActiveInterfaceName()
  let netType = getActiveInterfaceType()
  #let ssid = getSSID()
  let localIP = getLocalIP(ifaceName)
  
  # Evaluate Wi-Fi properties or fallback to physical connections
  let wifiQual = getWifiSignalStrength()
  let statusText = if wifiQual != -1: "\nSignal Quality: " & $wifiQual & "%" else: ""
  
  # Construct complete dashboard readout text
  return "Interface: " & ifaceName & " (" & netType & ")" &
    "\nSSID: " & #ssid & 
    "\nIP: " & localIP & 
    "\nSpeed Down: " & formatNetSpeed(speed.rx) & 
    "\nSpeed Up: " & formatNetSpeed(speed.tx) & 
    "\nTotal Down: " & formatNetData(totalNetBytes.rx) &
    "\nTotal Up: " & formatNetData(totalNetBytes.tx) & 
    statusText

proc onNetBtn(w: Widget, item: PanelItem) =
  debug "open network manager tool"
  exec(item)

# ----------------------------------------------------------------------------------------
#                                    Draw Image
# ----------------------------------------------------------------------------------------

proc drawNetImg(w: Widget): bool =
  ## Draws the widget image and returns true, false if no redraw required.
  if currentNetStyle == modern:
    let netType = getActiveInterfaceType()
    let quality = getWifiSignalStrength()
    let currentState = getNetworkState(quality, netType)

    if currentState == networkState and w.img != nil:
      return false
    
    networkState = currentState

    # Clear background before redraw
    clearBgImg(w)

    let iconSize = if p.iconSize > 24: p.iconSize - 4 else: p.iconSize
    let padding = (p.size - iconSize) / 2
    let iconPath = getStateIconPath(netType, currentState)

    # Load Icon
    echo "Load icon: ", iconPath
    let icon = try:
      readImage(iconPath)
    except:
      echo "Error: Icon not found"
      notFoundIcon()

    # Resize Icon
    let sizedIcon = icon.resize(iconSize, iconSize)
    w.img.draw(sizedIcon, translate(vec2(padding.float32, padding.float32)))
    return true

  else:
    # Clear background before redraw
    clearBgImg(w)

    let speed = getNetSpeed()
    let text = "D " & formatNetSpeed(speed.rx) & "\nU " & formatNetSpeed(speed.tx)
    font.size = 12
    font.paint.color = color(1, 1, 1)
    let layout = font.typeset(text, bounds = vec2(w.img.width.float, w.img.height.float), hAlign = CenterAlign, vAlign = MiddleAlign)
    w.img.fillText(layout, translate(vec2(0, 0)))
    return true

# ----------------------------------------------------------------------------------------
#                                    Create Widget
# ----------------------------------------------------------------------------------------

proc newNetWidget(item: PanelItem, pos: float32): Widget =
  currentNetStyle = item.style
  
  let startPos: array[2, int] =
    if p.pos == top or p.pos == bottom:
      [int(pos), 0]
    else:
      [0, int(pos)]

  let endPos: array[2, int] =
    if p.pos == top or p.pos == bottom:
      [int(pos) + int(p.size), int(p.size)]
    else:
      [int(p.size), int(pos) + int(p.size)]

  # Create Image
  let img = newImage(p.size, p.size)

  # Create callbacks
  let click: CallBack = (Event.click_l, proc(w: Widget) = onNetBtn(w, item))
  let callBacks: seq[CallBack] = @[click]

  # Create widget
  let widget: Widget = Widget(
    widgetType: network,
    startPos: startPos,
    endPos: endPos,
    img: img,
    callBacks: callBacks,
  )

  discard drawNetImg(widget)

  return widget
