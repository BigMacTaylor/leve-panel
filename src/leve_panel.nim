# ========================================================================================
#
#                                   Leve Panel
#                                  by Mac Taylor
#
# ========================================================================================

const version = "1.1.0"

import
  pkg/nayland/types/protocols/core/[shm_pool],
  pkg/nayland/bindings/protocols/[core, xdg_shell, xdg_decoration_unstable_v1],
  pkg/nayland/bindings/protocols/[wlr_layer_shell_unstable_v1],
  pkg/nayland/bindings/protocols/[cursor_shape_v1, tablet_v2],
  pkg/nayland/bindings/[libwayland]

import "wayland"/[xdg_output_unstable_v1]
import "wayland"/[ext_workspace_v1]

import std/[os, posix, parseopt, strutils, osproc, times]
import std/[nativesockets, net, monotimes]
import parsetoml
import pixie

# Wayland Native Bindings
proc prepare_read*(display: ptr wl_display): cint {.
    importc: "wl_display_prepare_read", dynlib: "libwayland-client.so.0".}
proc dispatch_pending*(display: ptr wl_display): cint {.
    importc: "wl_display_dispatch_pending", dynlib: "libwayland-client.so.0".}
proc read_events*(display: ptr wl_display): cint {.
    importc: "wl_display_read_events", dynlib: "libwayland-client.so.0".}
proc cancel_read*(display: ptr wl_display) {.importc: "wl_display_cancel_read",
    dynlib: "libwayland-client.so.0".}

# Import system calls
proc timerfd_create(clockid, flags: cint): cint {.importc, header: "<sys/timerfd.h>".}
proc timerfd_settime(
  fd: cint, flags: cint, newVal: ptr ITimerspec, oldVal: ptr ITimerspec
): cint {.importc, header: "<sys/timerfd.h>".}

# ----------------------------------------------------------------------------------------
#                                      Types
# ----------------------------------------------------------------------------------------

type
  Side* = enum
    none
    top
    bottom
    left
    right
    all

  PanelPos* = enum
    top
    bottom
    left
    right

  Layer* = enum
    background
    bottom
    top
    overlay

  WidgetState* = enum
    off       # Muted, Disconnected, or Critical Battery
    low       # Low volume, Weak Wi-Fi, Low Battery
    med       # Medium volume, OK/Good Wi-Fi, Medium Battery
    high      # High volume, Excellent Wi-Fi, Full Battery
    special   # Optional: Charging (Battery) or Custom flag

  WidgetType* = enum
    favorite
    clock
    volume
    menu
    power
    desktop
    cpu
    mem
    network
    battery
    media_controls
    now_playing
    custom

  WidgetSignals* = set[WidgetType]

  WidgetStyle* = enum
    classic   # Default style
    modern    # Shows status icons
    number
    dots
    pills

  Event* = enum
    click_l
    click_r
    click_m
    scroll_up
    scroll_down

  ImgUpdateProc* = proc(w: Widget): bool {.nimcall.}
  EventHandler* = proc(w: Widget) {.nimcall.}

  Button* = object
    xStart: int32
    xEnd: int32
    yStart: int32
    yEnd: int32

  Widget* = ref object
    img: Image
    imgProc: ImgUpdateProc
    handlers: array[Event, EventHandler]
    commands: array[Event, string]
    buttons: seq[Button]
    widgetType: WidgetType
    roundedSide: Side
    style: WidgetStyle
    hasDrawn: bool

type DisplayInfo = ref object
  name: string
  pos_x: int32
  pos_y: int32
  width: int32
  height: int32
  scale: int32
  changed: bool

type PointerState = object
  x, y: int32
  serial: uint32
  button: uint32
  btnPressed: bool
  motionPending: bool
  buttonPending: bool

type State = ref object
  display: ptr wl_display
  output: ptr wl_output
  outputMan: ptr zxdgOutputManagerV1
  registry: ptr wl_registry
  seat: ptr wl_seat
  ws_manager: ptr ext_workspace_manager_v1
  cursor_manager: ptr wp_cursor_shape_manager_v1
  cursor: ptr wp_cursor_shape_device_v1
  compositor: ptr wl_compositor
  shMem: ptr wl_shm
  xdgWmBase: ptr xdg_wm_base
  layerSurface: ptr zwlrLayerSurfaceV1
  layerShell: ptr zwlrLayerShellV1

type Surface = ref object of RootObj
  pos_x: int32
  pos_y: int32
  width: int32
  height: int32
  pixelData: ptr UncheckedArray[uint32]
  pixelDataSize: int32
  buffer: ptr wl_buffer
  surface: ptr wl_surface

type Panel = ref object of Surface
  config: string
  layer: Layer = bottom
  pos: PanelPos = bottom
  size: int32 = 46
  marginTop: int32 = 0
  marginBottom: int32 = 0
  marginLeft: int32 = 0
  marginRight: int32 = 0
  exclusiveZone: int32
  iconSize: int32 = 32
  radius: float = 0.0
  color: Color = parseHtmlColor("#070C1E")
  scrollUpCmd: string
  scrollDownCmd: string

type PopupSurface = ref object of Surface
  xdgSurface: ptr xdg_surface
  xdgPopup: ptr xdg_shell.xdg_popup
  parent: ptr zwlrLayerSurfaceV1

type Tooltip = ref object of PopupSurface
  widgetNum: int
  text: string

type
  Menu = ref object of PopupSurface
    text: string
    children: seq[SubMenu]
  SubMenu = ref object
    value: string
    children: seq[SubMenu]

type PanelItem = object
  widget: WidgetType
  style: WidgetStyle
  icon: string
  commands: array[Event, string]

type WsFlag = enum
  active
  urgent
  hidden

type WsFlags = set[WsFlag]

type WorkspaceData = object
  handle: ptr ext_workspace_handle_v1
  num: int
  name: string
  state: WsFlags

# ----------------------------------------------------------------------------------------
#                                   Global Variables
# ----------------------------------------------------------------------------------------

template debug(args: varargs[untyped]) =
  when not defined(release) and not defined(danger):
    system.debugEcho(args)

var useSwayIPC = false
var widgets: seq[Widget] = @[]
var workspaces: seq[WorkspaceData] = @[]
var displayInfo = DisplayInfo(name: "Unknown")
var pointerState = PointerState()
var s = State()
var p = Panel()
var tt = Tooltip()
var m = Menu()
setCurrentDir(getHomeDir())

# Forward Declarations
proc clearBgImg(w: Widget)
proc updateWidget(w: Widget)
proc updateTooltip(tooltip: ptr Tooltip)
proc createPopup(w: Widget, data: pointer)
func getBtnIndex*(w: Widget, x, y: int32): int {.inline.}

include "leve-panel"/[config, arg_parse, output, buffer, workspaces, sway]
include "leve-panel"/"widgets"/[favorites, clock, volume, menu, power, desktop, cpu, mem, network, battery, media, widgets]
include "leve-panel"/[menu, tooltip, popup, callbacks, panel]

# ----------------------------------------------------------------------------------------
#                                    Registry
# ----------------------------------------------------------------------------------------

proc globalRegistry(
    data: pointer, registry: ptr wl_registry, id: uint32, intf: ConstCStr, ver: uint32
) {.cdecl.} =

  let state = cast[ptr State](data)

  if $(intf) == "wl_output":
    state.output = cast[ptr wlOutput](registry.wl_registry_bind(id, addr wl_output_interface, 1))

  elif $(intf) == "zxdg_output_manager_v1":
    state.outputMan = cast[ptr zxdgOutputManagerV1](registry.wl_registry_bind(
      id, addr zxdg_output_manager_v1_interface, 2))

  elif $(intf) == "wl_seat":
    state.seat = cast[ptr wl_seat](registry.wl_registry_bind(id, addr wl_seat_interface, 6))
    discard state.seat.wl_seat_add_listener(addr seatListener, state.seat)

  elif $(intf) == "wp_cursor_shape_manager_v1":
    state.cursor_manager = cast[ptr wp_cursor_shape_manager_v1](registry.wl_registry_bind(id, addr wp_cursor_shape_manager_v1_interface, 1))

  elif $(intf) == "wl_compositor":
    state.compositor =
      cast[ptr wl_compositor](registry.wl_registry_bind(id, addr wl_compositor_interface, 4))

  elif $(intf) == "wl_shm":
    state.shMem = cast[ptr wl_shm](registry.wl_registry_bind(id, addr wl_shm_interface, 1))

  elif $(intf) == "xdg_wm_base":
    state.xdgWmBase =
      cast[ptr xdg_wm_base](registry.wl_registry_bind(id, addr xdg_wm_base_interface, 1))
    discard state.xdgWmBase.xdg_wm_base_add_listener(addr xdgBaseListener, nil)

  elif $(intf) == "zwlr_layer_shell_v1":
    state.layerShell = cast[ptr zwlrLayerShellV1](registry.wl_registry_bind(
      id, addr zwlr_layer_shell_v1_interface, 4))

  elif $(intf) == "ext_workspace_manager_v1":
    state.ws_manager = cast[ptr ext_workspace_manager_v1](registry.wl_registry_bind(id, addr ext_workspace_manager_v1_interface, 1))
    discard state.ws_manager.ext_workspace_manager_v1_add_listener(addr managerListener, nil)

proc removeGlobalRegistry(data: pointer, registry: ptr wl_registry, name: uint32) {.cdecl.} =
  # This space deliberately left blank
  discard

const registryListener = wlRegistryListener(
  global: globalRegistry,
  global_remove: removeGlobalRegistry
)

# ----------------------------------------------------------------------------------------
#                                    Setup FDs
# ----------------------------------------------------------------------------------------

proc getFDs(): array[5, TPollfd] =
  # Get Wayland FD
  let wl_fd = wl_display_get_fd(s.display)

  # Setup Timer FD
  let time_fd = timerfd_create(CLOCK_MONOTONIC, 0)
  var spec: Itimerspec
  spec.it_interval.tv_sec = posix.Time(1) # Repeat every 1s
  #spec.it_interval.tv_nsec = 500_000_000 # Repeat every 0.5s
  spec.it_value.tv_sec = posix.Time(1) # Start in 1s
  discard timerfd_settime(time_fd, 0, addr spec, nil)

  # Get Widget FDs, returns -1 if not running
  let sway_fd: cint = getSwayFD()
  let vol_fd: cint = getVolFD()
  let media_fd: cint = getMediaFD()

  result[0] = TPollfd(fd: wl_fd, events: POLLIN)
  result[1] = TPollfd(fd: time_fd, events: POLLIN)
  result[2] = TPollfd(fd: sway_fd, events: POLLIN)
  result[3] = TPollfd(fd: vol_fd, events: POLLIN)
  result[4] = TPollfd(fd: media_fd, events: POLLIN)

# ----------------------------------------------------------------------------------------
#                                    Main
# ----------------------------------------------------------------------------------------

proc main() =
  echo "\nStarting Leve-Panel...\n"

  # Connect to the Display
  s.display = wl_display_connect(nil)
  if s.display == nil:
    echo "Error: Failed to connect to Wayland display"
    return

  # Get registry
  s.registry = wl_display_get_registry(s.display)
  if s.registry == nil:
    echo "Error: Failed to get registry"
    #destroy(s.display)
    return

  # Add registry listener
  discard s.registry.wl_registry_add_listener(addr registryListener, addr s)
  discard wl_display_roundtrip(s.display)

  # Check if required interfaces were bound
  if s.compositor == nil:
    echo "Error: Wayland compositor not available"
    wl_registry_destroy(s.registry)
    #destroy(s.display)
    return

  if s.output == nil or s.outputMan == nil:
    echo "Error: Failed to get output"
    wl_registry_destroy(s.registry)
    #destroy(s.display)
    return

  # Bind output to get display dimensions
  s.outputMan.bindOutput(s.output)

  # Create surface
  p.surface = s.compositor.wl_compositor_create_surface()
  if p.surface == nil:
    echo "Error: Failed to create wayland surface"
    wl_registry_destroy(s.registry)
    #destroy(s.display)
    return

  if s.layerShell == nil:
    echo "Error: Failed to create layer shell"
    echo "Are you running Gnome?... yuck!\n"
    wl_surface_destroy(p.surface)
    wl_registry_destroy(s.registry)
    #destroy(s.display)
    return

  # Add surface to layer
  s.layerSurface = cast[ptr zwlr_layer_surface_v1](zwlr_layer_shell_v1_get_layer_surface(
    cast[ptr zwlr_layer_shell_v1](s.layerShell),
    p.surface,
    nil,
    cast[uint32](p.layer),
    cstring("leve-panel"),
  ))

  if s.layerSurface == nil:
    echo "Error: Failed to create layer surface"
    wl_surface_destroy(p.surface)
    wl_registry_destroy(s.registry)
    #destroy(s.display)
    return

  # Set size horizontal or vertical
  if p.pos == top or p.pos == bottom:
    s.layerSurface.zwlr_layer_surface_v1_set_size(uint32(displayInfo.width), uint32(p.size))
  else:
    s.layerSurface.zwlr_layer_surface_v1_set_size(uint32(p.size), uint32(displayInfo.height))

  # Push other windows out of the way
  s.layerSurface.zwlr_layer_surface_v1_set_exclusive_zone(p.exclusiveZone)

  # Set position on the screen
  case p.pos
  of PanelPos.top:
    s.layerSurface.zwlr_layer_surface_v1_set_anchor(13) # 13, 1
  of PanelPos.bottom:
    s.layerSurface.zwlr_layer_surface_v1_set_anchor(14) # 14, 2
  of PanelPos.left:
    s.layerSurface.zwlr_layer_surface_v1_set_anchor(7) # 7, 4
  of PanelPos.right:
    s.layerSurface.zwlr_layer_surface_v1_set_anchor(11) # 11, 8

  # Margins around the panel's edges (top, right, bottom, left)
  s.layerSurface.zwlr_layer_surface_v1_set_margin(p.marginTop, p.marginRight, p.marginBottom, p.marginLeft)

  # Listen for configure event
  discard s.layerSurface.zwlr_layer_surface_v1_add_listener(addr surfaceListener, addr p)

  # Commit surface
  p.surface.wl_surface_commit()

  # ----------------------------------------------------------------------------------------
  #                                  Event Loop
  # ----------------------------------------------------------------------------------------

  let fds = getFDs()

  echo "\nLeve-Panel: Clock Running... \n"

  while true:
    debug GC_getStatistics()
    debug "Mem: ", getOccupiedMem()

    # Prepare Wayland
    while prepareRead(s.display) != 0:
      discard dispatchPending(s.display)
    discard wl_display_flush(s.display)

    # Poll FDs (timeout of -1 means block indefinitely)
    if poll(addr fds[0], 5, -1) < 0:
      break

    var signals: WidgetSignals = {}

    # Handle Wayland Events
    if (fds[0].revents and POLLIN) != 0:
      discard read_events(s.display)
      discard dispatchPending(s.display)
    else:
      cancel_read(s.display)

    # Handle Timer Events
    if (fds[1].revents and POLLIN) != 0:
      var expirations: uint64
      discard read(fds[1].fd, addr expirations, sizeof(expirations))

      debug "\nTick: ", now().format("HH:mm:ss")

      let second = (epochTime().int mod 60)
      if second == 0: signals.incl(clock)
      if second mod 2 == 0: signals.incl({cpu, mem, network}) 
      if second mod 10 == 0: signals.incl(battery)

    # Handle Sway IPC Events
    if (fds[2].revents and POLLIN) != 0:
      if handleSwayIpcEvents(fds[2].fd):
        signals.incl(desktop)

    # Handle Volume Events
    if (fds[3].revents and POLLIN) != 0:
      handleVolumeEvents(fds[3].fd, signals)

    # Handle Media D-Bus Events
    if (fds[4].revents and POLLIN) != 0:
      handleMediaEvents(fds[4].fd, signals)

    # Update Widgets
    if signals != {}:
      p.surface.wl_surface_attach(p.buffer, 0, 0)
      var surfaceDamaged = false

      for widget in widgets:
        if widget.imgProc == nil: continue

        if widget.widgetType in signals:
          # The imgProc checks the state for change, redraws the widget and returns true.
          if widget.imgProc(widget):
            updateWidget(widget)   
            surfaceDamaged = true

      # Commit Wayland Surface
      if surfaceDamaged:
        debug "commit surface"
        p.surface.wl_surface_commit()

  # Cleanup
  if volProcess != nil:
    volProcess.terminate()
    volProcess.close()

  if mediaProcess != nil:
    mediaProcess.terminate()
    mediaProcess.close()

  if p.pixelData != nil:
    discard munmap(cast[pointer](p.pixelData), displayInfo.width * 4 * p.size)

  if s.seat != nil:
    s.seat.wl_seat_release()

proc cleanup() {.noconv.} =
  echo "\nProgram interrupted by user"
  echo "Performing cleanup..."

  if volProcess != nil:
    volProcess.terminate()
    volProcess.close()

  if mediaProcess != nil:
    mediaProcess.terminate()
    mediaProcess.close()

  quit(0)

proc handleSigTerm(sig: cint) {.noconv.} =
  cleanup()

when isMainModule:
  setControlCHook(cleanup)
  posix.signal(SIGTERM, handleSigTerm)

  if paramCount() > 2:
    echo "Error: Too many parameters entered"
    quit(1)
  else:
    p.config = parseArgs()
    parseConfig(p.config)

  # Get initial widget states
  if hasConfiguredWidget({WidgetType.volume}):
    checkVolStatus()
  if hasConfiguredWidget({WidgetType.now_playing, WidgetType.media_controls}):
    checkMediaStatus()

  main()
