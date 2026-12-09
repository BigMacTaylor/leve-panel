# ========================================================================================
#
#                                   Leve Panel
#                                   Callbacks
#
# ========================================================================================

var lastScrollTime = getMonoTime()
var lastPopupTime = getMonoTime()

func fixedToDouble(f: wl_fixed): float =
  return float(f / 256)

func fixedToInt*(f: wl_fixed): int32 {.inline.} =
  return int32(f) div 256

func isWithin*(btn: Button, x, y: int32): bool {.inline.} =
  x >= btn.xStart and x <= btn.xEnd and
  y >= btn.yStart and y <= btn.yEnd

func getBtnIndex*(w: Widget, x, y: int32): int {.inline.} =
  ## Scans backwards from top-most visual layers down to base layers.
  for i in countdown(w.buttons.high, 0):
    debug "button ", i
    if w.buttons[i].isWithin(x, y):
      return i
  return -1

# ----------------------------------------------------------------------------------------
#                                 Wayland Pointer Listeners
# ----------------------------------------------------------------------------------------

# Pointer Motion
proc pointerHandleMotion(
    data: pointer, pointer: ptr wl_pointer, time: uint32, surfaceX: wl_fixed, surfaceY: wl_fixed
) {.cdecl.} =
  # Convert Wayland fixed point to int32
  pointerState.x = fixedToInt(surfaceX)
  pointerState.y = fixedToInt(surfaceY)
  pointerState.motionPending = true

# Button Click
proc pointerHandleButton(
    data: pointer,
    pointer: ptr wl_pointer,
    serial: uint32,
    time: uint32,
    button: uint32,
    state: uint32,
) {.cdecl.} =

  pointerState.button = button
  pointerState.btnPressed = (state != 0)
  pointerState.serial = serial
  pointerState.buttonPending = true

# Enter Surface
proc pointerHandleEnter(
    data: pointer,
    pointer: ptr wl_pointer,
    serial: uint32,
    surface: ptr wlSurface,
    surfaceX: wl_fixed,
    surfaceY: wl_fixed,
) {.cdecl.} =
  echo "[Pointer] Entered surface"

  if s.cursor.isNil:
    echo "Setting cursor shape"
    s.cursor = s.cursor_manager.wp_cursor_shape_manager_v1_get_pointer(pointer)

  s.cursor.wp_cursor_shape_device_v1_set_shape(serial, wp_cursor_shape_device_v1_shape.WP_CURSOR_SHAPE_DEVICE_V1_SHAPE_DEFAULT.ord)

# Leave Surface
proc pointerHandleLeave(
    data: pointer, pointer: ptr wl_pointer, serial: uint32, surface: ptr wl_surface
) {.cdecl.} =
  #s.pointer.event = Event.leave
  echo "[Pointer] Left surface"

  destroyPopup(addr tt)
  tt.widgetNum = 0

# ----------------------------------------------------------------------------------------
#                               Scroll Handler
# ----------------------------------------------------------------------------------------

# Scroll on Surface
proc pointerHandleScroll(
    data: pointer, pointer: ptr wl_pointer, time: uint32, axis: uint32, value: wl_fixed
) {.cdecl.} =
  echo "[Pointer] Scroll on surface"
  echo axis
  echo value

  let now = getMonoTime()

  # Debounce scroll event
  if now < lastScrollTime + initDuration(milliseconds = 60): # 60
    if now < lastScrollTime + initDuration(milliseconds = 10): # 10
      lastScrollTime = now
    return

  var scrollEvent: Event
  var validScroll = false

  if axis == 0 and value == -3840:
    scrollEvent = scroll_up
    validScroll = true
  elif axis == 0 and value == 3840:
    scrollEvent = scroll_down
    validScroll = true

  if validScroll:
    for widget in widgets:
      # Check the main background button
      if widget.buttons[0].isWithin(pointerState.x, pointerState.y):
        if widget.handlers[scrollEvent] != nil:
          widget.handlers[scrollEvent](widget)
          lastScrollTime = now
          return
        elif widget.commands[scrollEvent] != "":
          runConfigCommand(widget, scrollEvent)
          lastScrollTime = now
          return
        
        break # Found it, stop looking

    # Global background scroll rules fallback fallback
    if scrollEvent == scroll_up and p.scrollUpCmd != "":
      discard execShellCmd(p.scrollUpCmd)
    elif scrollEvent == scroll_down and p.scrollDownCmd != "":
      discard execShellCmd(p.scrollDownCmd)

  lastScrollTime = now

# ----------------------------------------------------------------------------------------
#                                 Main Frame Dispatcher
# ----------------------------------------------------------------------------------------

proc pointerHandleFrame(data: pointer, pointer: ptr wl_pointer) {.cdecl.} =
  echo "[Pointer] Frame event"

  # Process pointer frame data
  if pointerState.motionPending:
    echo "[Pointer] Mouse moved: ", pointerState.x, " ", pointerState.y
    pointerState.motionPending = false

    var newNum = 0

    for i in 0 ..< widgets.len:
      if widgets[i].buttons[0].isWithin(pointerState.x, pointerState.y):
        echo "[Pointer] Hovering ", widgets[i].widgetType
        newNum = i + 1
        break

    if newNum != tt.widgetNum:
      destroyPopup(addr tt)
      tt.widgetNum = newNum
      if newNum != 0:
        let now = getMonoTime()
        if now > lastPopupTime + initDuration(milliseconds = 1500):
          sleep(600)
        lastPopupTime = now
        widgets[newNum - 1].createTooltip()

  if pointerState.buttonPending:
    echo "[Pointer] Button \'", pointerState.button, "\' pressed: ", pointerState.btnPressed, " ", pointerState.x, " ", pointerState.y
    pointerState.buttonPending = false

    if pointerState.btnPressed:
      var clickEvent: Event
      var validClick = true

      case pointerState.button
      of 272: clickEvent = click_l  # Hardware Left Mouse
      of 273: clickEvent = click_r  # Hardware Right Mouse
      of 274: clickEvent = click_m  # Hardware Middle Mouse
      else: validClick = false

      if validClick:
        for widget in widgets:
          if widget.buttons[0].isWithin(pointerState.x, pointerState.y):
            if widget.handlers[clickEvent] != nil:
              widget.handlers[clickEvent](widget)
            elif widget.commands[clickEvent] != "":
              runConfigCommand(widget, clickEvent)
            
            break # Found it, stop looking

proc onAxisSource(data: pointer, pointer: ptr wl_pointer, axisSource: uint32) {.cdecl.} =
  discard

proc onAxisStop(data: pointer, pointer: ptr wl_pointer, time, axis: uint32) {.cdecl.} =
  discard

proc onAxisDiscrete(data: pointer, pointer: ptr wl_pointer, axis: uint32, discrete: int32) {.cdecl.} =
  discard

const pointerListener = wlPointerListener(
  enter: pointerHandleEnter,
  leave: pointerHandleLeave, # Handle leave if needed
  motion: pointerHandleMotion,
  button: pointerHandleButton,
  axis: pointerHandleScroll, # Handle scroll if needed
  frame: pointerHandleFrame,
  axis_source: onAxisSource,
  axis_stop: onAxisStop,
  axis_discrete: onAxisDiscrete,
)

# Get Seat
proc seatCapabilities(data: pointer, seat: ptr wl_seat, capabilities: uint32) {.cdecl.} =
  let pointer = wl_seat_get_pointer(seat)
  if pointer == nil:
    echo "Error: Failed to get wayland pointer"

  # Add pointer listener
  discard pointer.wl_pointer_add_listener(addr pointerListener, seat)

proc seatName(data: pointer, seat: ptr wl_seat, name: ConstCStr) {.cdecl.} =
  echo "[Seat] Name: ", $name, "\n"

# Needed to convert 'const char*name' to cstring
type CSeatNameCallback = proc (d: pointer, s: ptr wl_seat, n: cstring) {.cdecl.}

let seatListener = wl_seat_listener(
  capabilities: seatCapabilities,
  name: cast[CSeatNameCallback](seatName)
)
