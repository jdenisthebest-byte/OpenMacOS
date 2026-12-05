"""Lightweight launch helpers. Never changes network policy or browser security."""
import os
from pathlib import Path
from urllib.parse import urlsplit


def checked_url(url):
    if url is None:
        return None
    if url == 'about:blank':
        return url
    if not isinstance(url, str) or len(url) > 8192 or any(ord(c) <= 32 or ord(c) == 127 for c in url):
        raise ValueError('URL must be an absolute HTTP(S) URL without whitespace')
    parsed = urlsplit(url)
    if parsed.scheme not in ('http', 'https') or not parsed.hostname or parsed.username is not None or parsed.password is not None:
        raise ValueError('only absolute HTTP(S) URLs and about:blank are supported')
    return url


def cache_settings(profile, low_memory, cache_mib):
    if cache_mib is not None:
        if low_memory:
            raise ValueError('--low-memory and --cache-mib are mutually exclusive')
        if not isinstance(cache_mib, int) or isinstance(cache_mib, bool) or not 64 <= cache_mib <= 1024:
            raise ValueError('cache size must be 64..1024 MiB')
    elif low_memory:
        cache_mib = 128
    return (profile if profile is not None else ('lowmem' if low_memory else 'cache-' + str(cache_mib) if cache_mib is not None else 'default')), cache_mib


def warm_files(paths, budget_mib=32):
    """Read a bounded amount into the OS page cache, with no persistent process.

    The user explicitly requests this before a later launch. Not a disk-cache
    purge or a guarantee of cold-start improvement. Never touches profile data.
    """
    if not isinstance(budget_mib, int) or not 1 <= budget_mib <= 64:
        raise ValueError('warm budget must be 1..64 MiB')
    remaining = budget_mib * 1024**2
    total = 0
    seen = set()
    for p in paths:
        if remaining == 0:
            break
        p = Path(p)
        if not p.is_file() or p.is_symlink():
            continue
        with p.open('rb') as f:
            st = os.fstat(f.fileno())
            key = (st.st_dev, st.st_ino)
            if key in seen:
                continue
            seen.add(key)
            # Reuse a 256 KiB buffer rather than allocate a whole executable.
            buf = bytearray(min(256 * 1024, remaining))
            while remaining:
                n = f.readinto(memoryview(buf)[:min(len(buf), remaining)])
                if not n:
                    break
                remaining -= n
                total += n
    return {'bytes_read': total, 'budget_mib': budget_mib, 'files_read': len(seen)}
