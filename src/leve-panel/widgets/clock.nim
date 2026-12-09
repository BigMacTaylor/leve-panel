# ========================================================================================
#
#                                   Leve Panel
#                                  Clock Widget
#
# ========================================================================================

proc getClockTT(): string =
  let now = now()
  let text = now.format("dddd, MMMM d")

  return text

proc getTime(): string =
  let now = now()
  let time = now.format("h:mm tt")

  return time

proc getDateTime(): string =
  let now = now()
  let time = now.format("h:mm tt")
  let date = now.format("MM/d/YYYY")

  return time & "\n" & date

proc drawClockImg*(w: Widget): bool {.nimcall.} =
  let isModern = w.style == modern
  let text = if isModern: getDateTime() else: getTime()

  # Clear background before redraw
  clearBgImg(w)

  font.size = if isModern: 15 else: 18
  font.paint.color = color(1, 1, 1)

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
