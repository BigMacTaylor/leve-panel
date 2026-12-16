# ========================================================================================
#
#                                   Leve Panel
#                                  Media Player
#
# ========================================================================================

type MediaState = object
  title: string
  artist: string
  isPlaying: bool

var curMedia = MediaState(title: "", artist: "", isPlaying: true)
var oldMedia = MediaState(title: "INITIAL", artist: "INITIAL", isPlaying: false)

var mediaProcess: Process

proc getMediaFD(): cint =
  if not hasConfiguredWidget({WidgetType.now_playing, WidgetType.media_controls}):
    return -1

  try:
    mediaProcess = startProcess(
      "bash",
      args = [
        "-c",
        "dbus-monitor --session \"type='signal',interface='org.freedesktop.DBus.Properties',member='PropertiesChanged'\" | grep --line-buffered -E 'PlaybackStatus|xesam:title|xesam:artist|string \"|variant    string \"'"
      ],
      options = {poUsePath}
    )

    result = cint(mediaProcess.outputHandle())

    # Set non-blocking mode so posix.read never hangs the event loop
    let flags = fcntl(result, F_GETFL, 0)
    discard fcntl(result, F_SETFL, flags or O_NONBLOCK)

  except Exception as e:
    echo "Error starting media watcher: ", e.msg
    result = -1

proc checkMediaStatus() =
  ## Get initial media info at startup
  echo "\nChecking media status... \n"
  let (raw, exitCode) = execCmdEx("playerctl metadata --format '{{status}}::LEVE::{{title}}::LEVE::{{artist}}'")
  if exitCode != 0 or raw.strip() == "":
    echo "\nError: Could not get media info."
    return

  let parts = raw.strip().split("::LEVE::")
  if parts.len >= 3:
    curMedia.isPlaying = (parts[0] == "Playing")
    curMedia.title = parts[1].strip()
    curMedia.artist = parts[2].strip()

proc truncateText(text: string, maxLen: int): string =
  if text.len > maxLen:
    return text[0 ..< maxLen - 3] & "..."
  return text

proc getMediaTT(): string =
  if curMedia.title == "":
    return "Media Player\nNo tracks active"

  let statusStr = if curMedia.isPlaying: "Playing" else: "Paused"
  return "Status: " & statusStr & "\nTitle: " & curMedia.title & "\nArtist: " & curMedia.artist

var nextProperty: string = ""

proc handleMediaEvents(fd: cint, signals: var WidgetSignals) =
  var buf: array[4096, char]
  var rawBuffer = ""

  while true:
    let bytesRead = posix.read(fd, addr buf[0], buf.len - 1)
    if bytesRead > 0:
      buf[bytesRead] = '\0'
      rawBuffer.add($cast[cstring](addr buf[0]))
    else:
      break # pipe cleared

  if rawBuffer.len == 0:
    return

  # Loop through each line in buffer
  for rawLine in rawBuffer.splitLines():
    let line = rawLine.strip()
    if line == "": continue

    # Get the property keys
    if "PlaybackStatus" in line:
      nextProperty = "status"
    elif "xesam:title" in line:
      nextProperty = "title"
    elif "xesam:artist" in line:
      nextProperty = "artist"

    # Get values from lines containing quotation marks
    else:
      let startIdx = line.find("\"")
      if startIdx != -1 and nextProperty != "":
        let endIdx = line.find("\"", startIdx + 1)
        if endIdx != -1:
          var val = line[startIdx + 1 ..< endIdx].strip()

          if val.startsWith("https://") or val.startsWith("http://"):
            let parts = val.replace("https://", "").replace("http://", "").split('/')
            if parts.len > 0: val = parts[0] & " (Tab Link)"

          case nextProperty
          of "status":
            curMedia.isPlaying = ("Playing" in val)
            signals.incl({now_playing, media_controls})
            debug "Match State -> ", val
          of "title":
            curMedia.title = val
            signals.incl(now_playing)
            debug "Match Title -> ", val
          of "artist":
            curMedia.artist = if val == "" or val == "[]": "Browser Audio" else: val
            signals.incl(now_playing)
            debug "Match Artist -> ", val
          else:
            discard

          # Reset property
          nextProperty = ""

# ----------------------------------------------------------------------------------------
#                               Now Playing
# ----------------------------------------------------------------------------------------

proc drawNowPlayingImg(w: Widget): bool {.nimcall.} =
  let horizontal = p.pos == top or p.pos == bottom
  let totalWidth = int32(w.img.width)
  let totalHeight = int32(w.img.height)

  if curMedia.title == oldMedia.title and 
     curMedia.artist == oldMedia.artist and 
     w.img != nil:
    return false

  oldMedia.title = curMedia.title
  oldMedia.artist = curMedia.artist

  # Clear background and clear hit detection map
  clearBgImg(w)

  if curMedia.title != "":
    font.paint.color = color(1, 1, 1)
    
    if horizontal:
      font.size = 12
      let truncatedTitle = truncateText(curMedia.title, 22)
      let truncatedArtist = truncateText(curMedia.artist, 18)
      let displayString = truncatedTitle & "\n" & truncatedArtist
      let layout = font.typeset(displayString, bounds = vec2(totalWidth.float, totalHeight.float), hAlign = CenterAlign, vAlign = MiddleAlign)
      w.img.fillText(layout, translate(vec2(0, 0)))
    else:
      font.size = 9
      let displayString = truncateText(curMedia.title, 8)
      let layout = font.typeset(displayString, bounds = vec2(totalWidth.float, totalHeight.float), hAlign = CenterAlign, vAlign = MiddleAlign)
      w.img.fillText(layout, translate(vec2(0, 0)))

  return true

# ----------------------------------------------------------------------------------------
#                             Media Controls
# ----------------------------------------------------------------------------------------

proc drawMediaControlsImg(w: Widget): bool {.nimcall.} =
  let horizontal = p.pos == top or p.pos == bottom
  let widgetPosX = w.buttons[0].xStart
  let widgetPosY = w.buttons[0].yStart
  let totalWidth = int32(w.img.width)
  let totalHeight = int32(w.img.height)

  if curMedia.isPlaying == oldMedia.isPlaying and w.img != nil:
    return false

  oldMedia.isPlaying = curMedia.isPlaying

  # Clear background and clear hit detection map
  clearBgImg(w)
  w.buttons.setLen(0)

  # Re-add background wrapper as button 0
  w.buttons.add(Button(xStart: widgetPosX, xEnd: widgetPosX + totalWidth, yStart: widgetPosY, yEnd: widgetPosY + totalHeight))

  # Scale down control icons
  #let iconSize = if p.iconSize > 20: p.iconSize - 6 else: p.iconSize - 2
  let iconSize = if p.iconSize > 20: p.iconSize - 14 else: p.iconSize - 10

  let playIconName = if curMedia.isPlaying: "media-playback-pause-symbolic.png" else: "media-playback-start-symbolic.png"
  let baseIconDir = getConfigDir() / "icons"
  let systemIconDir = "/usr/share/leve-panel/icons"
  
  let prevPath = if fileExists(baseIconDir / "media-skip-backward-symbolic.png"): baseIconDir / "media-skip-backward-symbolic.png" else: systemIconDir / "media-skip-backward-symbolic.png"
  let playPath = if fileExists(baseIconDir / playIconName): baseIconDir / playIconName else: systemIconDir / playIconName
  let nextPath = if fileExists(baseIconDir / "media-skip-forward-symbolic.png"): baseIconDir / "media-skip-forward-symbolic.png" else: systemIconDir / "media-skip-forward-symbolic.png"

  let prevIcon = getCachedIcon(prevPath, iconSize)
  let playIcon = getCachedIcon(playPath, iconSize)
  let nextIcon = getCachedIcon(nextPath, iconSize)

  if horizontal:
    let singleBtnWidth = totalWidth div 3

    # Compute positions for buttons
    w.buttons.add(Button(xStart: widgetPosX, xEnd: widgetPosX + singleBtnWidth, yStart: widgetPosY, yEnd: widgetPosY + totalHeight))
    w.buttons.add(Button(xStart: widgetPosX + singleBtnWidth, xEnd: widgetPosX + (singleBtnWidth * 2), yStart: widgetPosY, yEnd: widgetPosY + totalHeight))
    w.buttons.add(Button(xStart: widgetPosX + (singleBtnWidth * 2), xEnd: widgetPosX + totalWidth, yStart: widgetPosY, yEnd: widgetPosY + totalHeight))

    # Center and draw buttons
    let padY = (totalHeight - iconSize) div 2
    let prevPadX = ((singleBtnWidth - iconSize) div 2)
    let playPadX = singleBtnWidth + ((singleBtnWidth - iconSize) div 2)
    let nextPadX = (singleBtnWidth * 2) + ((singleBtnWidth - iconSize) div 2)

    w.img.draw(prevIcon, translate(vec2(prevPadX.float32, padY.float32)))
    w.img.draw(playIcon, translate(vec2(playPadX.float32, padY.float32)))
    w.img.draw(nextIcon, translate(vec2(nextPadX.float32, padY.float32)))

  else:
    let singleBtnHeight = totalHeight div 3

    # Compute positions for buttons
    w.buttons.add(Button(xStart: widgetPosX, xEnd: widgetPosX + totalWidth, yStart: widgetPosY, yEnd: widgetPosY + singleBtnHeight))
    w.buttons.add(Button(xStart: widgetPosX, xEnd: widgetPosX + totalWidth, yStart: widgetPosY + singleBtnHeight, yEnd: widgetPosY + (singleBtnHeight * 2)))
    w.buttons.add(Button(xStart: widgetPosX, xEnd: widgetPosX + totalWidth, yStart: widgetPosY + (singleBtnHeight * 2), yEnd: widgetPosY + totalHeight))

    # Center and draw buttons
    let padX = (totalWidth - iconSize) div 2
    let prevPadY = ((singleBtnHeight - iconSize) div 2)
    let playPadY = singleBtnHeight + ((singleBtnHeight - iconSize) div 2)
    let nextPadY = (singleBtnHeight * 2) + ((singleBtnHeight - iconSize) div 2)

    w.img.draw(prevIcon, translate(vec2(padX.float32, prevPadY.float32)))
    w.img.draw(playIcon, translate(vec2(padX.float32, playPadY.float32)))
    w.img.draw(nextIcon, translate(vec2(padX.float32, nextPadY.float32)))

  return true

# ----------------------------------------------------------------------------------------
#                                    Callbacks
# ----------------------------------------------------------------------------------------

proc onMediaControlsClick(w: Widget) {.nimcall.} =
  let hitIdx = w.getBtnIndex(pointerState.x, pointerState.y)
  if hitIdx == -1: return

  case hitIdx
  of 1:
    debug "Media Widget: Skip Backwards"
    discard execShellCmd("playerctl previous")
  of 2:
    debug "Media Widget: Toggling playback state"
    discard execShellCmd("playerctl play-pause")
    curMedia.isPlaying = not curMedia.isPlaying
  of 3:
    debug "Media Widget: Skip Forwards"
    discard execShellCmd("playerctl next")
  else:
    runConfigCommand(w, click_l)
    return

  if tt.surface != nil:
    let statusStr = if curMedia.isPlaying: "Playing" else: "Paused"
    tt.text = "Media Player (" & statusStr & ")"
    updateTooltip(addr tt)
    tt.surface.wl_surface_commit()

  p.surface.wl_surface_attach(p.buffer, 0, 0)
  if w.imgProc(w):
    updateWidget(w)
    p.surface.wl_surface_commit()
