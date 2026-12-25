# ========================================================================================
#
#                                   Leve Panel
#                                   Sway Setup
#
# ========================================================================================

import std/[json]

const
  IpcTypeSubscribe = 2'u32
  IPC_MAGIC = "i3-ipc"

proc getWsFromJson(json: string): int =
  # Parse the string into a JSON node
  let eventNode = try:
    parseJson(json)
  except:
    return getCurrentWS()

  if not eventNode.hasKey("change"):
    return getCurrentWS()

  # Parse the "change" event
  let eventType = eventNode["change"].getStr()

  if eventType == "focus":
    echo "[Sway] Change focus"

    let oldWS = eventNode["old"]["name"].getStr()
    echo "[Sway] Old ws: ", oldWS
    let newWS = parseInt(eventNode["current"]["name"].getStr())
    echo "[Sway] New ws: ", newWS

    for workspace in workspaces.mitems:
      if workspace.num == newWS:
        workspace.state = workspace.state + {active}
      else:
        workspace.state.excl(active)

    return newWS

  elif eventType == "init":
    let newWS = parseInt(eventNode["current"]["name"].getStr())
    echo "[Sway] Init ws: ", newWS

    var wsData: WorkspaceData
    wsData.num = newWS

    var low = 0
    var high = workspaces.len

    # Find lower bound of workspaces
    while low < high:
      let mid = low + (high - low) div 2
      if workspaces[mid].num < newWS:
        low = mid + 1
      else:
        high = mid

    workspaces.insert(wsData, low)
    return getCurrentWS()

#[
    # TODO fix always false?
    let focus = eventNode["current"]["focused"].getbool()
    echo "init ws focus ", focus

    if focus:
      return newWS
    else:
      echo parseJson(json)
      return getCurrentWS()
]#

  elif eventType == "empty":
    let curWS = parseInt(eventNode["current"]["name"].getStr())
    echo "[Sway] Remove ws: ", curWS

    for i in 0 ..< workspaces.len:
      if workspaces[i].num == curWS:
        workspaces.delete(i)
        return getCurrentWS()

proc initSwayWorkspaces() =
  let (output, exitCode) = execCmdEx("swaymsg -t get_workspaces")

  if exitCode != 0:
    echo "Error: Could not connect to sway"
    return

  let json = try:
    parseJson(output)
  except:
    echo "Error: Could not parse json"
    return

  for workspace in json:
    var wsData: WorkspaceData
    wsData.num = parseInt(workspace["name"].getStr())
    # Find focused workspace
    if workspace["focused"].getBool():
      wsData.state = wsData.state + {active}
    workspaces.add(wsData)

proc createIpcPacket(msgType: uint32, payload: string): string =
  ## Create a Sway IPC message packet with headers: Magic string, length, and type
  let len = payload.len.int32
  result = IPC_MAGIC & "\0\0\0\0" & "\x02\0\0\0" # 2 for subscribe
  # Replace \0\0\0\0 with our actual len (in little endian)
  result[6] = char(len and 0xFF)
  result[7] = char((len shr 8) and 0xFF)
  result[8] = char((len shr 16) and 0xFF)
  result[9] = char((len shr 24) and 0xFF)
  result.add(payload)

proc readExact(fd: cint, bytesToRead: int): string =
  ## Read an exact amount of bytes from the socket
  result = newString(bytesToRead)
  var totalRead = 0
  while totalRead < bytesToRead:
    let chunk = read(fd, result[totalRead].addr, bytesToRead - totalRead)
    if chunk <= 0:
      echo("Error: Sway connection closed or failed while reading.")
      break
    totalRead += chunk

proc handleSwayIpcEvents(fd: var cint, signals: var WidgetSignals) =
  ## Reads pending events from the Sway socket
  debug "recieved sway event"

  # Read the 14-Byte Response Header
  let headerBytes = try:
    readExact(fd, 14)
  except Exception as e:
    echo "Error reading Sway IPC header: ", e.msg
    echo "Disabling Sway IPC socket."
    discard close(fd)
    fd = -1
    return

  # Verify magic string
  if headerBytes[0..5] != "i3-ipc":
    echo "Error: Invalid IPC magic string received."
    echo "Disabling Sway IPC socket."
    discard close(fd)
    fd = -1
    return

  # Get payload length from bytes 6 to 9
  var replyLen: uint32
  copyMem(addr replyLen, addr headerBytes[6], 4)

  # Get message type from bytes 10 to 13
  #var replyType: uint32
  #copyMem(addr replyType, addr headerBytes[10], 4)

  # Read JSON Payload for the first event
  let json = readExact(fd, int(replyLen))
  discard getWsFromJson(json)
  signals.incl(desktop)

  # Check if more rapid events filled up the OS buffer.
  var checkFd = TPollfd(fd: fd, events: POLLIN)
  
  while poll(addr checkFd, 1, 0) > 0:
    let nextHeader = readExact(fd, 14)
    if nextHeader[0..5] != "i3-ipc":
      echo "Error: Invalid IPC magic string received."
      echo "Disabling Sway IPC socket."
      discard close(fd)
      fd = -1
      break
    
    var nextLen: uint32
    copyMem(addr nextLen, addr nextHeader[6], 4)

    # Read JSON Payload for the remaining events
    let nextJson = readExact(fd, int(nextLen))
    discard getWsFromJson(nextJson)

  echo "[Sway] Event finished. \n"

func parseNum(text: string): int =
  var numStr = ""

  for c in text:
    if c.isDigit:
      numStr.add(c)
    elif numStr.len > 0:
      break

  if numStr.len == 0:
    raise newException(ValueError, "No digits found in version string: " & text)
 
  return parseInt(numStr)

func getVersionNum(s: string): tuple[major: int, minor: int, patch: int] =
  let parts = s.split('.')

  if (parts.len < 2) or (parts.len > 3):
    raise newException(ValueError, "Invalid version format: " & s)

  let major = parts[0].parseNum()
  let minor = parts[1].parseNum()
  let patch = if parts.len > 2:
    parts[2].parseNum()
  else: 0

  return (major, minor, patch)

proc getSwayFD(): cint =
  # Get the Sway Socket Path
  let socketPath = getEnv("SWAYSOCK")
  if socketPath.len == 0:
    echo "Warning: SWAYSOCK environment variable not set. Is Sway running?"
    return -1

  # Get Sway Version Number
  let (output, exitCode) = execCmdEx("sway -v")
  if exitCode != 0:
    echo "Error: Could not get Sway version number"
    return -1

  # Split by space and grab the last part (the "1.11")
  let parts = output.split(' ')
  let verString = parts[^1]

  let version = try:
    getVersionNum(verString.strip)
  except:
    echo "Error: Invalid Sway version number"
    return -1

  # If Sway version > 1.12 use ext_workspace protocol
  if version >= getVersionNum("1.12"):
    return -1

  # Create UNIX FD for sway
  let sway_fd = createNativeSocket(AF_UNIX, SOCK_STREAM, IPPROTO_NONE)
  if sway_fd == osInvalidSocket:
    echo "Error: Could not create socket file descriptor."
    quit(1)

  # Copy socketPath address to sockAddress var
  var sockAddress: Sockaddr_un
  sockAddress.sun_family = Domain.AF_UNIX.TSaFamily
  # Handle string bounds checking safely for the socket struct length
  let copyLen = min(socketPath.len, sockAddress.sun_path.high)
  copyMem(addr sockAddress.sun_path[0], addr socketPath[0], copyLen)

  # Connect FD to sockAddress
  if connect(sway_fd, cast[ptr SockAddr](addr sockAddress), SockLen(sizeof(sockAddress))) != 0:
    echo "Error: Failed to connect to SWAYSOCK."
    close(sway_fd)
    return -1

  # Send the Subscription Payload
  let payload = """["workspace"]"""
  let packet = createIpcPacket(IpcTypeSubscribe, payload)
  
  let bytesSent = send(sway_fd, addr packet[0], packet.len.int32, 0'i32)
  if bytesSent < 0:
    echo "Error: Failed to send subscription payload."
    close(sway_fd)
    return -1

  # Get initial desktops
  initSwayWorkspaces()
  useSwayIPC = true

  return cint(sway_fd)
