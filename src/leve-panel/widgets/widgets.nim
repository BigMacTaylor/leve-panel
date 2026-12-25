# ========================================================================================
#
#                                   Leve Panel
#                                    Widgets
#
# ========================================================================================

proc updateWidget(w: Widget) =
  if w.buttons.len == 0: return
  let mainBox = w.buttons[0]
  let width = mainBox.xEnd - mainBox.xStart
  let height = mainBox.yEnd - mainBox.yStart

  if width <= 0 or height <= 0: return

  # Copy new image to image data
  let panelStride = p.width
  var panelRowStart = mainBox.yStart * panelStride + mainBox.xStart
  var widgetRowStart = 0
  let rowBytes = width * 4 # 4 bytes per pixel (RGBA8888)

  for i in 0 ..< height:
    copyMem(
      p.pixelData[panelRowStart].addr,
      w.img.data[widgetRowStart].addr, 
      rowBytes
    )
    panelRowStart += panelStride
    widgetRowStart += width

  # Damage Surface
  p.surface.wl_surface_damage(
    mainBox.xStart,
    mainBox.yStart,
    width,
    height
  )

# ----------------------------------------------------------------------------------------
#                                    Create Widgets
# ----------------------------------------------------------------------------------------

proc createWidget(item: PanelItem, pos: float32, side: Side): Widget =
  let horizontal = p.pos == top or p.pos == bottom
  let startX = if horizontal: int(pos) else: 0
  let startY = if horizontal: 0 else: int(pos)

  var width = int(p.size)
  var height = int(p.size)

  # Calculate Widget Size
  case item.widget
  of clock:
    width = if horizontal: int(p.size * 2) else: int(p.size)
    height = if horizontal: int(p.size) else: int(p.size * 2)

  of media_controls:
    width = if horizontal: int(p.size * 2) else: int(p.size)
    height = if horizontal: int(p.size) else: int(p.size * 2)

  of now_playing:
    width = if horizontal: int(p.size * 3) else: int(p.size)
    height = if horizontal: int(p.size) else: int(p.size * 2)

  of desktop:
    if item.style != number:
      width = if horizontal: int(p.size * 4) else: int(p.size)
      height = if horizontal: int(p.size) else: int(p.size * 4)

  else:
    discard

  # Create Widget
  result = Widget(
    img: newImage(width, height),
    buttons: @[],
    commands: [
      click_l: "", click_r: "", click_m: "", scroll_up: "", scroll_down: ""
    ],
    widgetType: item.widget,
    roundedSide: side,
    style: item.style,
  )

  # Add the widget background as button 0
  result.buttons.add(Button(
    xStart: int32(startX),
    xEnd:   int32(startX + width),
    yStart: int32(startY),
    yEnd:   int32(startY + height)
  ))

  # Add Image Proc
  case item.widget
  #of favorite: result.imgProc = drawFavImg(item.icon)
  of favorite:
    discard drawFavImg(result, item.icon)

  of clock:    result.imgProc = drawClockImg
  of menu:     result.imgProc = drawMenuImg
  of power:    result.imgProc = drawPowerImg
  of cpu:      result.imgProc = drawCpuImg
  of mem:      result.imgProc = drawMemImg
  of media_controls: result.imgProc = drawMediaControlsImg
  of now_playing:    result.imgProc = drawNowPlayingImg

  of volume:   
    result.imgProc = if item.style == number: volTextImg else: volIconImg

  of network:
    result.imgProc = if item.style == number: netTextImg else: netIconImg

  of battery:
    result.imgProc = if item.style == number: batTextImg else: batIconImg

  of desktop:  result.imgProc = case item.style
    of classic:
      if horizontal: hDesktopClassicImg else: vDesktopClassicImg
    of modern:
      if horizontal: hDesktopNumbersImg else: vDesktopNumbersImg
    of dots:
      if horizontal: hDesktopDotImg else: vDesktopDotImg
    of pills:
      if horizontal: hDesktopPillImg else: vDesktopPillImg
    else:
      desktopNumImg

  else:
    discard

  # Bulk copy any custom explicit scroll/click actions cached from TOML keys
  for ev in low(Event)..high(Event):
    if item.commands[ev] != "":
      result.commands[ev] = item.commands[ev]

  # Default handlers for specialized components
  if item.widget == volume and getSinkStatus():
    result.handlers[click_l] = onMute
    result.handlers[scroll_up] = volUp
    result.handlers[scroll_down] = volDown

  if item.widget == media_controls:
    result.handlers[click_l] = onMediaControlsClick

  if item.widget == desktop:
    result.handlers[click_l] = onWsSwitcher
#[
  case item.widget
  of favorite:
    result.commands[click_l] = item.exec
    result.commands[click_r] = item.icon # Custom routing for icon string
    result.handlers[click_l] = onFavClick

  of clock:
    result.commands[click_l] = item.exec
    result.handlers[click_l] = onClock

  of volume:
    result.commands[click_m] = item.exec
    if getSinkStatus():
      result.handlers[click_m] = onVolClick
      result.handlers[click_l] = onMute
      result.handlers[scroll_up] = volUp
      result.handlers[scroll_down] = volDown

  of menu:
    result.commands[click_l] = item.exec
    result.handlers[click_l] = onMenuBtn

  of desktop:
    result.commands[click_l] = item.exec
    result.handlers[click_l] = onWsSwitcher

  of network:
    result.commands[click_l] = item.exec
    result.handlers[click_l] = onNetBtn

  of cpu, mem, power:
    result.commands[click_l] = item.exec

  else:
    discard
]#

  # Run structural initialization frame pass immediately
  if result.imgProc != nil:
    discard result.imgProc(result)

  result.hasDrawn = true
