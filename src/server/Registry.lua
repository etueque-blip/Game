-- Shared table of all server services (filled by Main.server.lua).
-- Services reference each other through it lazily to avoid require cycles.
return {}
