# ========================================================================================
#
#                                   Leve Panel
#                                 Volume Widget
#
# ========================================================================================

var oldVol = -2
var oldVolMute = false
var oldVolState = WidgetState.off

var curVol = -1
var curVolMute = false
var curVolState = WidgetState.off

var volProcess: Process

proc getSinkStatus(): bool =
  try:
    var p = startProcess("pactl", args = ["get-sink-volume", "@DEFAULT_SINK@"], options = {poUsePath})
    let status = p.waitForExit(1000)

    if p.running():
      p.terminate()

    p.close()
    return status == 0
  except Exception:
    return false

proc getVolFD(): cint =
  if not hasConfiguredWidget({WidgetType.volume}):
    return -1

  if not getSinkStatus():
    return -1

  try:
    volProcess = startProcess("pactl", args = ["subscribe"], options = {poUsePath})

    sleep(50)
    if not volProcess.running():
      volProcess.close()
      volProcess = nil
      return -1

    result = cint(volProcess.outputHandle())

    # Set non-blocking mode so posix.read never hangs the event loop
    let flags = fcntl(result, F_GETFL, 0)
    discard fcntl(result, F_SETFL, flags or O_NONBLOCK)

  except Exception as e:
    echo "Error starting volume watcher: ", e.msg
    volProcess = nil
    result = -1

proc getMute(): bool =
  #let cmd = """amixer get Master | grep -q "\[off\]" && echo "Muted" || echo "Unmuted" """
  let cmd = """pactl get-sink-mute @DEFAULT_SINK@ | grep -oP 'Mute: \K.*' """
  let (output, status) = execCmdEx(cmd)

  if status != 0:
    echo "Error: Could not get mute status"
    return false

  if output.strip() == "yes": # "Muted"
    return true
  elif output.strip() == "no": # "Unmuted"
    return false
  else:
    echo "Error: Could not get mute status"
    return false

proc getVolume(): int =
  #let cmd = "amixer get Master | awk -F'[][]' '/Left:/ { print $2 }' | tr -d '%'"
  let cmd = """pactl get-sink-volume @DEFAULT_SINK@ | grep -Po '\d+(?=%)' | head -n 1 """
  let (output, status) = execCmdEx(cmd)

  if status != 0:
    echo "Error: Could not get volume level"
    return 100

  return
    try: 
      parseInt(output.strip)
    except:
      echo "Error: Could not get volume level"
      100

proc getVolState(): WidgetState =
  if curVolMute or curVol <= 0: return WidgetState.off
  elif curVol <= 50: return WidgetState.low
  elif curVol <= 75: return WidgetState.med
  else: # curVol > 75
    return WidgetState.high

proc checkVolStatus() =
  echo "\nChecking volume status... \n"
  if getSinkStatus():
    curVolMute = getMute()
    curVol = getVolume()
    curVolState = getVolState()
  else:
    echo "\nError: Could not get sink status."
    echo "Is pulse-audio running?"
    if volProcess != nil:
      volProcess.terminate()
      volProcess.close()
      volProcess = nil

proc handleVolumeEvents(fd: cint, signals: var WidgetSignals) =
  var buf: array[1024, char]
  var rawBuffer = ""

  while true:
    let bytesRead = posix.read(fd, addr buf[0], buf.len - 1)
    if bytesRead > 0:
      buf[bytesRead] = '\0'
      rawBuffer.add($cast[cstring](addr buf[0]))
    else:
      break # Pipe cleared

  if rawBuffer.len == 0:
    return

  if "sink" in rawBuffer or "Event 'change'" in rawBuffer:
    debug "Update volume state"
    curVol = getVolume()
    curVolMute = getMute()
    curVolState = getVolState()
    signals.incl(volume)

# ----------------------------------------------------------------------------------------
#                                    Draw Image
# ----------------------------------------------------------------------------------------

proc volTextImg(w: Widget): bool {.nimcall.} =
  ## Draws the widget text and returns true, false if no redraw required.
  if w.hasDrawn and curVol == oldVol and curVolMute == oldVolMute:
    return false

  oldVol = curVol
  oldVolMute = curVolMute

  # Clear background before redraw
  clearBgImg(w)

  let text = if curVolMute: "VOL\n" & "\xA0\xA0" & "Mute"
    else: "VOL\n" & "\xA0\xA0" & $curVol & "%"
  
  font.size = 14
  font.paint.color = color(1, 1, 1) # White text
  
  # Center text both horizontally and vertically
  let layout = font.typeset(
    text, 
    bounds = vec2(w.img.width.float, w.img.height.float), 
    hAlign = CenterAlign, 
    vAlign = MiddleAlign
  )
  w.img.fillText(layout, translate(vec2(0, 0)))

  return true

proc volIconImg(w: Widget): bool {.nimcall.} =
  ## Draws the widget image and returns true, false if no redraw required.
  if w.hasDrawn and curVolState == oldVolState:
    return false

  oldVolState = curVolState

  # Clear background before redraw
  clearBgImg(w)

  let iconSize =
    if p.iconSize > 24:
      p.iconSize - 4
    else:
      p.iconSize

  let padding = (p.size - iconSize) / 2
  let iconPath = getStateIconPath("volume", curVolState)
  let sizedIcon = getCachedIcon(iconPath, iconSize)

  w.img.draw(sizedIcon, translate(vec2(padding.float32, padding.float32)))

  return true

# ----------------------------------------------------------------------------------------
#                                    Callbacks
# ----------------------------------------------------------------------------------------

proc onMute(w: Widget) =
  debug "on mute"
  let cmd = "pactl set-sink-mute @DEFAULT_SINK@ "

  if curVolMute:
    curVolMute = false
    discard execShellCmd(cmd & "0")
    tt.text = "Volume: " & $curVol & "%"
  else:
    curVolMute = true
    discard execShellCmd(cmd & "1")
    tt.text = "Volume: Muted"

  # Update tooltip
  updateTooltip(addr tt)
  tt.surface.wl_surface_commit()

  # Update state and Image
  curVolState = getVolState()

  p.surface.wl_surface_attach(p.buffer, 0, 0)
  if w.imgProc(w):
    updateWidget(w)
    p.surface.wl_surface_commit()

proc volUp(w: Widget) =
  debug "volume up"

  # Check bounds
  if curVol >= 100 and not curVolMute:
    return

  let cmd = "pactl set-sink-volume @DEFAULT_SINK@ "

  # Change current volume level
  if curVol < 95:
    curVol = curVol + 5
    discard execShellCmd(cmd & $curVol & "%")
  else:
    curVol = 100
    discard execShellCmd(cmd & "100%")

  # Unmute on scroll up
  if curVolMute:
    curVolMute = false
    let muteCmd = "pactl set-sink-mute @DEFAULT_SINK@ "
    discard execShellCmd(muteCmd & "0")
  debug "mute state ", curVolMute

  # Update tooltip
  tt.text = "Volume: " & $curVol & "%"
  updateTooltip(addr tt)
  tt.surface.wl_surface_commit()

  # Update state and Image
  curVolState = getVolState()

  p.surface.wl_surface_attach(p.buffer, 0, 0)
  if w.imgProc(w):
    updateWidget(w)
    p.surface.wl_surface_commit()

proc volDown(w: Widget) =
  debug "volume down"

  # Check bounds
  if curVol <= 0:
    return

  let cmd = "pactl set-sink-volume @DEFAULT_SINK@ "

  # Change current volume level
  if curVol > 5:
    curVol = curVol - 5
    discard execShellCmd(cmd & $curVol & "%")
  else:
    curVol = 0
    discard execShellCmd(cmd & "0%")

  # Update tooltip
  tt.text = "Volume: " & $curVol & "%"
  updateTooltip(addr tt)
  tt.surface.wl_surface_commit()

  # Update state and Image
  curVolState = getVolState()

  p.surface.wl_surface_attach(p.buffer, 0, 0)
  if w.imgProc(w):
    updateWidget(w)
    p.surface.wl_surface_commit()
