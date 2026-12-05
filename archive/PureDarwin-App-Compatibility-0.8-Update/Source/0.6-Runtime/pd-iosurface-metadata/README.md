# IOSurface compatibility

The color-space CFString key is backed by the native IOSurface value
store. The stock surface uses one shared Mach entry for its metadata and
pixel allocation. This layer returns the real nonvolatile state and
explicitly rejects volatile or empty transitions rather than claiming
to purge a buffer or destroying shared metadata. The VM fixture checks
the color property readback and native backing bytes before and after
a rejected transition. This is not full purgeable memory management.

Reference: [PureDarwin IOSurface allocation](https://github.com/PureDarwin/PureDarwin/blob/4edd63a20f65ca941233ee7cd4da01fe5e4f0953/src/Frameworks/IOSurface/IOSurface.c).
