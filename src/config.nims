--mm:orc
--threads:off

when defined(gcc):
  switch("passC", "-Wno-incompatible-pointer-types")

if defined(release) or defined(danger):
  switch("opt", "speed")
