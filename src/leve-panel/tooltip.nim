# ========================================================================================
#
#                                   Leve Panel
#                                    Tooltip
#
# ========================================================================================

proc newTooltipImg(tooltip: ptr Tooltip): Image =
  echo "\nDrawing tooltip... "

  let width = tooltip.width
  let height = tooltip.height

  # Draw tooltip background
  var img = newImage(width, height)
  img.fill(rgba(40, 40, 40, 255)) # Dark gray

  # Draw text
  let text = tooltip.text
  font.size = 14
  font.paint.color = color(1, 1, 1) # White

  # Center text both horizontally and vertically
  let layout = font.typeset(
    text,
    bounds = vec2(img.width.float, img.height.float),
    hAlign = CenterAlign,  # Horizontal: Left, Center, Right
    vAlign = MiddleAlign   # Vertical: Top, Middle, Bottom
  )

  # Draw the text within the specified bounds, centered
  img.fillText(layout, translate(vec2(0, 0)))

  return img

proc updateTooltip(tooltip: ptr Tooltip) =
  let width = tooltip.width
  let height = tooltip.height

  # Draw tooltip
  let img = newTooltipImg(tooltip)

  # Copy new image to shared buffer
  copyMem(tooltip.pixelData, img.data[0].addr, tooltip.pixelDataSize)

  # Attach and Damage
  tooltip.surface.wl_surface_attach(tooltip.buffer, 0, 0)
  tooltip.surface.wl_surface_damage(0, 0, width, height)

proc createTooltip(w: Widget) =
  echo "create tooltip"
  tt.height = 30

  case w.widgetType
  of WidgetType.clock:
    tt.width = 160
    tt.text = getClockTT()

  of WidgetType.volume:
    tt.width = 100
    if curVolMute:
      tt.text = "Volume: Muted"
    else:
      tt.text = "Volume: " & $curVol & "%"

  of WidgetType.network:
    tt.height = 140 
    tt.width = 160
    tt.text = getNetworkTT()

  of WidgetType.battery:
    tt.height = 40
    tt.width = 180
    tt.text = getBatteryTT()

  of WidgetType.media_controls, WidgetType.now_playing:
    tt.text = getMediaTT()
    let lines = tt.text.splitLines()
    var maxLineLen = 0
    for line in lines:
      if line.len > maxLineLen: maxLineLen = line.len
    tt.height = int32(lines.len * 20 + 10)
    tt.width = int32(maxLineLen * 6 + 20)
    if tt.width < 140: tt.width = 140
    if tt.height < 40: tt.height = 40

  else:
    return

  w.createPopup(addr tt)
