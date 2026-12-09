# ========================================================================================
#
#                                   Leve Panel
#                                 Desktop Widget
#
# ========================================================================================

proc desktopNumImg(w: Widget): bool {.nimcall.} =
  let text = $getCurrentWS()
  font.size = 15
  font.paint.color = color(1, 1, 1) # White

  # Clear the old background
  clearBgImg(w)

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

# ----------------------------------------------------------------------------------------
#                                    Dots
# ----------------------------------------------------------------------------------------

proc hDesktopDotImg(w: Widget): bool {.nimcall.} =
  let widgetPosX = w.buttons[0].xStart
  let widgetPosY = w.buttons[0].yStart 
  let panelSize = int32(p.size)
  let centerX = panelSize * 2
  let radius = panelSize div 10

  # Clear the old background and button positions
  clearBgImg(w)
  w.buttons.setLen(0)

  # Re-add the main background as button 0
  w.buttons.add(Button(
    xStart: widgetPosX, 
    xEnd:   widgetPosX + int32(w.img.width),
    yStart: widgetPosY,
    yEnd:   widgetPosY + int32(w.img.height)
  ))

  # Row configuration
  let numBtns = int32(getNumWorkspaces())
  let gap: int32 = 10 # Gap between dots
  let btnRowWidth = (numBtns * radius * 2) + (gap * (numBtns - 1))
  let startX = centerX - (btnRowWidth div 2) + radius
  let startY = panelSize div 2

  let ctx = w.img.newContext()
  ctx.fillStyle = rgba(255, 255, 255, 255)

  var btnNum: int32 = 0

  for ws in workspaces:
    if hidden notin ws.state:
      let btnPosX = startX + (btnNum * (radius * 2 + gap))
      btnNum.inc

      # Calculate the clickable area for each button
      let currentRadius = if active in ws.state: radius + 2 else: radius
      let clickPadding: int32 = 4 # Padding to make small dots easier to click
      let btnStartX = btnPosX - (currentRadius + clickPadding)
      let btnEndX   = btnPosX + (currentRadius + clickPadding)
      let btnStartY = startY - (currentRadius + clickPadding)
      let btnEndY   = startY + (currentRadius + clickPadding)

      # Add button positions to widget
      w.buttons.add(Button(
        xStart: widgetPosX + btnStartX,
        xEnd:   widgetPosX + btnEndX,
        yStart: widgetPosY + btnStartY,
        yEnd:   widgetPosY + btnEndY
      ))

      ctx.fillCircle(circle(
        vec2(float32(btnPosX), float32(startY)), 
        float32(currentRadius)
      ))

  return true

proc vDesktopDotImg(w: Widget): bool {.nimcall.} =
  let widgetPosX = w.buttons[0].xStart
  let widgetPosY = w.buttons[0].yStart 
  let panelSize = int32(p.size)
  let centerY = panelSize * 2
  let radius = panelSize div 10

  # Clear the old background and button positions
  clearBgImg(w)
  w.buttons.setLen(0)

  # Re-add the main background as button 0
  w.buttons.add(Button(
    xStart: widgetPosX, 
    xEnd:   widgetPosX + int32(w.img.width),
    yStart: widgetPosY,
    yEnd:   widgetPosY + int32(w.img.height)
  ))

  # Row configuration
  let numBtns = int32(getNumWorkspaces())
  let gap: int32 = 10 
  let btnColHeight = (numBtns * radius * 2) + (gap * (numBtns - 1))
  let startX = panelSize div 2
  let startY = centerY - (btnColHeight div 2) + radius
  
  let ctx = w.img.newContext()
  ctx.fillStyle = rgba(255, 255, 255, 255)

  var btnNum: int32 = 0

  for ws in workspaces:
    if hidden notin ws.state:
      let btnPosY = startY + (btnNum * (radius * 2 + gap))
      btnNum.inc

      # Calculate the clickable area for each button
      let currentRadius = if active in ws.state: radius + 2 else: radius
      let clickPadding: int32 = 4 # Padding to make small dots easier to click
      let btnStartX = startX - (currentRadius + clickPadding)
      let btnEndX   = startX + (currentRadius + clickPadding)
      let btnStartY = btnPosY - (currentRadius + clickPadding)
      let btnEndY   = btnPosY + (currentRadius + clickPadding)

      # Add button positions to widget
      w.buttons.add(Button(
        xStart: widgetPosX + btnStartX,
        xEnd:   widgetPosX + btnEndX,
        yStart: widgetPosY + btnStartY,
        yEnd:   widgetPosY + btnEndY
      ))

      ctx.fillCircle(circle(
        vec2(float32(startX), float32(btnPosY)), 
        float32(currentRadius)
      ))

  return true

# ----------------------------------------------------------------------------------------
#                                    Pills
# ----------------------------------------------------------------------------------------

proc hDesktopPillImg(w: Widget): bool {.nimcall.} =
  let widgetPosX = w.buttons[0].xStart
  let widgetPosY = w.buttons[0].yStart
  let totalWidth = int32(w.img.width)
  let totalHeight = int32(w.img.height)

  # Clear the old background and button positions
  clearBgImg(w)
  w.buttons.setLen(0)

  # Re-add the main background as button 0
  w.buttons.add(Button(
    xStart: widgetPosX,
    xEnd:   widgetPosX + totalWidth,
    yStart: widgetPosY,
    yEnd:   widgetPosY + totalHeight
  ))

  let ctx = w.img.newContext()
  font.size = 14

  # Row configuration
  let btnSpace: int32 = 0
  let btnPaddingX: int32 = 4
  let btnPaddingY: int32 = 4

  # Count visible workspaces and sum up text
  var numBtns: int32 = 0
  var textWidth: int32 = 0

  for ws in workspaces:
    if hidden notin ws.state:
      numBtns.inc
      let layout = font.typeset($ws.num, bounds = vec2(totalWidth.float, totalHeight.float))
      textWidth += int32(layout.layoutBounds().x)

  if numBtns == 0: return true

  # Calculate total width of buttons
  let totalSpace = btnSpace * (numBtns - 1)
  let totalPadding = numBtns * (btnPaddingX * 2)
  let totalBtnWidth = textWidth + totalSpace + totalPadding

  # Calculate starting position for buttons
  var btnPosX = (totalWidth - totalBtnWidth) div 2

  # Draw button for each visible workspace
  for ws in workspaces:
    if hidden notin ws.state:
      let isActive = active in ws.state
      let label = $ws.num

      # Calculate text geometry
      let layout = font.typeset(label, bounds = vec2(totalWidth.float, totalHeight.float))
      let textBounds = layout.layoutBounds()
      let textWidth = int32(textBounds.x)
      let textHeight = int32(textBounds.y)

      # Calculate the clickable area for each button
      let startY = (totalHeight - textHeight) div 2
      let btnPosY = startY - btnPaddingY
      let btnWidth  = textWidth + (btnPaddingX * 2)
      let btnHeight = textHeight + (btnPaddingY * 2)

      # Draw active background BEFORE drawing text layer
      if isActive:
        ctx.fillStyle = rgba(255, 255, 255, 40) # Subtle white (15% opacity)
        ctx.fillRoundedRect(
          rect(btnPosX.float, btnPosY.float, btnWidth.float, btnHeight.float),
          4.0 # Corner roundness radius
        )

      # Add button positions to widget
      w.buttons.add(Button(
        xStart: widgetPosX + btnPosX,
        xEnd:   widgetPosX + btnPosX + btnWidth,
        yStart: widgetPosY + btnPosY,
        yEnd:   widgetPosY + btnPosY + btnHeight
      ))

      # Draw the text over the background
      font.paint.color = if isActive: color(1, 1, 1) else: color(0.6, 0.6, 0.6)
      w.img.fillText(layout, translate(vec2((btnPosX + btnPaddingX).float, startY.float)))

      btnPosX += btnWidth + btnSpace

  return true

proc vDesktopPillImg(w: Widget): bool {.nimcall.} =
  let widgetPosX = w.buttons[0].xStart
  let widgetPosY = w.buttons[0].yStart
  let totalWidth = int32(w.img.width)
  let totalHeight = int32(w.img.height)

  # Clear the old background and button positions
  clearBgImg(w)
  w.buttons.setLen(0)

  # Re-add the main background as button 0
  w.buttons.add(Button(
    xStart: widgetPosX,
    xEnd:   widgetPosX + totalWidth,
    yStart: widgetPosY,
    yEnd:   widgetPosY + totalHeight
  ))

  let ctx = w.img.newContext()
  font.size = 14

  # Row configuration
  let btnSpace: int32 = 0
  let btnPaddingX: int32 = 8
  let btnPaddingY: int32 = 1

  # Count visible workspaces and sum up text
  var numBtns: int32 = 0
  var textHeight: int32 = 0

  for ws in workspaces:
    if hidden notin ws.state:
      numBtns.inc
      let layout = font.typeset($ws.num, bounds = vec2(totalWidth.float, totalHeight.float))
      textHeight += int32(layout.layoutBounds().y)

  if numBtns == 0: return true

  # Calculate total width of buttons
  let totalSpace = btnSpace * (numBtns - 1)
  let totalPadding = numBtns * (btnPaddingY * 2)
  let totalBtnHeight = textHeight + totalSpace + totalPadding

  # Calculate starting position for buttons
  var btnPosY = (totalHeight - totalBtnHeight) div 2

  # Draw button for each visible workspace
  for ws in workspaces:
    if hidden notin ws.state:
      let isActive = active in ws.state
      let label = $ws.num

      # Calculate text geometry
      let layout = font.typeset(label, bounds = vec2(totalWidth.float, totalHeight.float))
      let textBounds = layout.layoutBounds()
      let textWidth = int32(textBounds.x)
      let textHeight = int32(textBounds.y)

      # Calculate the clickable area for each button
      let startX = (totalWidth - textWidth) div 2
      let btnPosX = startX - btnPaddingX
      let btnWidth  = textWidth + (btnPaddingX * 2)
      let btnHeight = textHeight + (btnPaddingY * 2)

      # Draw active background BEFORE drawing text layer
      if isActive:
        ctx.fillStyle = rgba(255, 255, 255, 40) # Subtle white (15% opacity)
        ctx.fillRoundedRect(
          rect(btnPosX.float, btnPosY.float, btnWidth.float, btnHeight.float),
          4.0 # Corner roundness radius
        )

      # Add button positions to widget
      w.buttons.add(Button(
        xStart: widgetPosX + btnPosX,
        xEnd:   widgetPosX + btnPosX + btnWidth,
        yStart: widgetPosY + btnPosY,
        yEnd:   widgetPosY + btnPosY + btnHeight
      ))

      # Draw the text over the background
      font.paint.color = if isActive: color(1, 1, 1) else: color(0.6, 0.6, 0.6)
      w.img.fillText(layout, translate(vec2(startX.float, (btnPosY + btnPaddingY).float)))

      btnPosY += btnHeight + btnSpace

  return true

# ----------------------------------------------------------------------------------------
#                                    Numbers
# ----------------------------------------------------------------------------------------

proc hDesktopNumbersImg(w: Widget): bool {.nimcall.} =
  let widgetPosX = w.buttons[0].xStart
  let widgetPosY = w.buttons[0].yStart
  let totalWidth = int32(w.img.width)
  let totalHeight = int32(w.img.height)

  # Clear the old background and button positions
  clearBgImg(w)
  w.buttons.setLen(0)

  # Re-add the main background as button 0
  w.buttons.add(Button(
    xStart: widgetPosX,
    xEnd:   widgetPosX + totalWidth,
    yStart: widgetPosY,
    yEnd:   widgetPosY + totalHeight
  ))

  # Row configuration
  font.size = 15
  let btnSpace: int32 = 8

  # Count visible workspaces and sum up text
  var numBtns: int32 = 0
  var textWidth: int32 = 0

  for ws in workspaces:
    if hidden notin ws.state:
      numBtns.inc
      let layout = font.typeset($ws.num, bounds = vec2(totalWidth.float, totalHeight.float))
      textWidth += int32(layout.layoutBounds().x)

  if numBtns == 0: return true

  # Calculate total width of buttons
  let totalSpace = btnSpace * (numBtns - 1)
  let totalBtnWidth = textWidth + totalSpace

  # Calculate starting position for buttons
  var btnPosX = (totalWidth - totalBtnWidth) div 2

  # Draw button for each visible workspace
  for ws in workspaces:
    if hidden notin ws.state:
      let isActive = active in ws.state
      let label = $ws.num

      # Calculate text geometry
      let layout = font.typeset(label, bounds = vec2(totalWidth.float, totalHeight.float))
      let textBounds = layout.layoutBounds()
      let textWidth = int32(textBounds.x)
      let textHeight = int32(textBounds.y)

      # Vertically center text block
      let startY = (totalHeight - textHeight) div 2

      # Add button positions to widget
      w.buttons.add(Button(
        xStart: widgetPosX + btnPosX,
        xEnd:   widgetPosX + btnPosX + textWidth,
        yStart: widgetPosY + startY,
        yEnd:   widgetPosY + startY + textHeight
      ))

      # Draw the text over the background
      font.paint.color = if isActive: color(1, 1, 1) else: color(0.5, 0.5, 0.5)
      w.img.fillText(layout, translate(vec2(btnPosX.float, startY.float)))

      btnPosX += textWidth + btnSpace

  return true

proc vDesktopNumbersImg(w: Widget): bool {.nimcall.} =
  let widgetPosX = w.buttons[0].xStart
  let widgetPosY = w.buttons[0].yStart
  let totalWidth = int32(w.img.width)
  let totalHeight = int32(w.img.height)

  # Clear the old background and button positions
  clearBgImg(w)
  w.buttons.setLen(0)

  # Re-add the main background as button 0
  w.buttons.add(Button(
    xStart: widgetPosX,
    xEnd:   widgetPosX + totalWidth,
    yStart: widgetPosY,
    yEnd:   widgetPosY + totalHeight
  ))

  # Row configuration
  font.size = 15
  let btnSpace: int32 = 0

  # Count visible workspaces and sum up text
  var numBtns: int32 = 0
  var textHeight: int32 = 0

  for ws in workspaces:
    if hidden notin ws.state:
      numBtns.inc
      let layout = font.typeset($ws.num, bounds = vec2(totalWidth.float, totalHeight.float))
      textHeight += int32(layout.layoutBounds().y)

  if numBtns == 0: return true

  # Calculate total width of buttons
  let totalSpace = btnSpace * (numBtns - 1)
  let totalBtnHeight = textHeight + totalSpace

  # Calculate starting position for buttons
  var btnPosY = (totalHeight - totalBtnHeight) div 2

  # Draw button for each visible workspace
  for ws in workspaces:
    if hidden notin ws.state:
      let isActive = active in ws.state
      let label = $ws.num

      # Calculate text geometry
      let layout = font.typeset(label, bounds = vec2(totalWidth.float, totalHeight.float))
      let textBounds = layout.layoutBounds()
      let textWidth = int32(textBounds.x)
      let textHeight = int32(textBounds.y)

      # Horizontally center text block
      let startX = (totalWidth - textWidth) div 2

      # Add button positions to widget
      w.buttons.add(Button(
        xStart: widgetPosX + startX,
        xEnd:   widgetPosX + startX + textWidth,
        yStart: widgetPosY + btnPosY,
        yEnd:   widgetPosY + btnPosY + textHeight
      ))

      # Draw the text over the background
      font.paint.color = if isActive: color(1, 1, 1) else: color(0.5, 0.5, 0.5)
      w.img.fillText(layout, translate(vec2(startX.float, btnPosY.float)))

      btnPosY += textHeight + btnSpace

  return true

# ----------------------------------------------------------------------------------------
#                                    Classic
# ----------------------------------------------------------------------------------------

proc hDesktopClassicImg(w: Widget): bool {.nimcall.} =
  let widgetPosX = w.buttons[0].xStart
  let widgetPosY = w.buttons[0].yStart
  let totalWidth = int32(w.img.width)
  let totalHeight = int32(w.img.height)

  # Clear the old background and button positions
  clearBgImg(w)
  w.buttons.setLen(0)

  # Re-add the main background as button 0
  w.buttons.add(Button(
    xStart: widgetPosX,
    xEnd:   widgetPosX + totalWidth,
    yStart: widgetPosY,
    yEnd:   widgetPosY + totalHeight
  ))

  # Row configuration
  font.size = 14
  var fullText = ""

  # Count visible workspaces and sum up text
  for ws in workspaces:
    if hidden notin ws.state:
      if active in ws.state:
        fullText.add("[" & $ws.num & "]")
      else:
        fullText.add("\xA0" & $ws.num & "\xA0")

  let fullLayout = font.typeset(fullText, bounds = vec2(totalWidth.float, totalHeight.float))
  let totalTextBounds = fullLayout.layoutBounds()

  # Calculate total text geometry
  let textHeight = int32(totalTextBounds.y)
  let startY = (totalHeight - textHeight) div 2
  let totalBtnWidth = int32(totalTextBounds.x)

  # Calculate starting position for buttons
  var btnPosX = (totalWidth - totalBtnWidth) div 2

  # Draw button for each visible workspace
  for ws in workspaces:
    if hidden notin ws.state:
      let label = if active in ws.state: "[" & $ws.num & "]"
        else: "\xA0" & $ws.num & "\xA0"

      # Calculate text geometry
      let layout = font.typeset(label, bounds = vec2(totalWidth.float, totalHeight.float))
      let textWidth = int32(layout.layoutBounds().x)

      # Add button positions to widget
      w.buttons.add(Button(
        xStart: widgetPosX + btnPosX,
        xEnd:   widgetPosX + btnPosX + textWidth,
        yStart: widgetPosY + startY,
        yEnd:   widgetPosY + startY + textHeight
      ))

      btnPosX += textWidth

  let layout = font.typeset(
    fullText,
    bounds = vec2(totalWidth.float, totalHeight.float),
    hAlign = CenterAlign,
    vAlign = MiddleAlign
  )

  # Draw the text over the background
  font.paint.color = color(1, 1, 1) # Solid White
  w.img.fillText(layout, translate(vec2(0, 0)))
  return true

proc vDesktopClassicImg(w: Widget): bool {.nimcall.} =
  let widgetPosX = w.buttons[0].xStart
  let widgetPosY = w.buttons[0].yStart
  let totalWidth = int32(w.img.width)
  let totalHeight = int32(w.img.height)

  # Clear the old background and button positions
  clearBgImg(w)
  w.buttons.setLen(0)

  # Re-add the main background as button 0
  w.buttons.add(Button(
    xStart: widgetPosX,
    xEnd:   widgetPosX + totalWidth,
    yStart: widgetPosY,
    yEnd:   widgetPosY + totalHeight
  ))

  # Row configuration
  font.size = 14
  var numBtns: int32 = 0
  var totalBtnHeight: int32 = 0

  # Count visible workspaces and sum up text
  for ws in workspaces:
    if hidden notin ws.state:
      numBtns.inc
      let label = if active in ws.state: "[" & $ws.num & "]" else: "\xA0" & $ws.num & "\xA0"
      let layout = font.typeset(label, bounds = vec2(totalWidth.float, totalHeight.float))
      totalBtnHeight += int32(layout.layoutBounds().y)

  if numBtns == 0: return true

  # Calculate starting position for buttons
  var btnPosY = (totalHeight - totalBtnHeight) div 2
  var fullText = ""

  # Draw button for each visible workspace
  for ws in workspaces:
    if hidden notin ws.state:
      let isActive = active in ws.state
      let label = if isActive: "[" & $ws.num & "]" else: "\xA0" & $ws.num & "\xA0"

      fullText.add(label & "\n")

      # Calculate text geometry
      let layout = font.typeset(label, bounds = vec2(totalWidth.float, totalHeight.float))
      let bounds = layout.layoutBounds()
      let textWidth = int32(bounds.x)
      let textHeight = int32(bounds.y)

      # Center horizontally across the side panel width
      let startX = (totalWidth - textWidth) div 2

      # Add button positions to widget
      w.buttons.add(Button(
        xStart: widgetPosX + startX,
        xEnd:   widgetPosX + startX + textWidth,
        yStart: widgetPosY + btnPosY,
        yEnd:   widgetPosY + btnPosY + textHeight
      ))

      btnPosY += textHeight

  let layout = font.typeset(
    fullText,
    bounds = vec2(totalWidth.float, totalHeight.float),
    hAlign = CenterAlign,
    vAlign = MiddleAlign
  )

  # Draw the text over the background
  font.paint.color = color(1, 1, 1) # Solid White
  w.img.fillText(layout, translate(vec2(0, 0)))
  return true

# ----------------------------------------------------------------------------------------
#                                    Callbacks
# ----------------------------------------------------------------------------------------

proc onWsSwitcher(w: Widget) {.nimcall.} =
  let hitIdx = w.getBtnIndex(pointerState.x, pointerState.y)
  if hitIdx == -1: return

  if hitIdx == 0:
    runConfigCommand(w, click_l)
    return

  if hitIdx <= workspaces.len:
    let ws = workspaces[hitIdx - 1] # Subtract 1 because index 0 is the widget
    debug "Switching to workspace: ", ws.num
    if useSwayIPC:
      activateSwayWS(ws.num)
    else:
      if s.ws_manager != nil and ws.handle != nil:
        s.ws_manager.activateWS(ws.handle)

