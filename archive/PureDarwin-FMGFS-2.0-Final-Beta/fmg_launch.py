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


def memory_headroom(proc=Path('/proc'), cgroup=Path('/sys/fs/cgroup')):
    """Return conservative Linux available memory, capped by cgroup v2 limits.

    No guessed amount when MemAvailable is missing. A low budget or observed
    PSI pressure skips prewarming. On unsupported platforms return unknown.
    """
    proc, cgroup = Path(proc), Path(cgroup)
    try:
        available = next(int(line.split()[1])*1024 for line in
                         (proc/'meminfo').read_text().splitlines()
                         if line.startswith('MemAvailable:'))
    except (OSError, ValueError, StopIteration, IndexError):
        return None, 'memory availability unknown'
    pressure_files = [proc/'pressure'/'memory']
    try:
        membership = next((line[3:] for line in (proc/'self'/'cgroup').read_text().splitlines()
                           if line.startswith('0::')), None)
    except OSError:
        membership = None
    if membership is not None:
        if not membership.startswith('/') or '..' in Path(membership).parts:
            return None, 'unrecognized cgroup path'
        current = cgroup / membership.lstrip('/')
        # Every parent limit can constrain the same process. Never assume
        # unlimited memory merely because the leaf says max.
        for directory in (current, *current.parents):
            if directory != cgroup and cgroup not in directory.parents:
                break
            try:
                limit = (directory/'memory.max').read_text().strip()
                if limit != 'max':
                    available = min(available, max(0, int(limit)-int((directory/'memory.current').read_text())))
            except (OSError, ValueError):
                # A missing controller at the hierarchy root is normal;
                # an unreadable leaf is unknown rather than safe to prewarm.
                if directory == current:
                    return None, 'cgroup memory headroom unknown'
            pressure_files.append(directory/'memory.pressure')
            if directory == cgroup:
                break
    for path in pressure_files:
        try:
            for line in path.read_text().splitlines():
                kind, *values = line.split()
                avg = float(next(v.split('=',1)[1] for v in values if v.startswith('avg10=')))
                if (kind == 'full' and avg >= 0.2) or (kind == 'some' and avg >= 5.0):
                    return max(0, available), 'memory pressure'
        except (OSError, ValueError, StopIteration):
            pass
    return max(0, available), 'ok'


def auto_warm_files(paths, budget_mib=32, *, proc=Path('/proc'), cgroup=Path('/sys/fs/cgroup')):
    """Explicit adaptive warm request; never automatically runs on launch."""
    if not isinstance(budget_mib, int) or not 1 <= budget_mib <= 64:
        raise ValueError('warm budget must be 1..64 MiB')
    available, reason = memory_headroom(proc,cgroup)
    mib = None if available is None else available//1024**2
    if reason != 'ok' or mib is None or mib < 512:
        return {'bytes_read':0,'budget_mib':0,'files_read':0,'available_mib':mib,
                'skipped':reason if reason != 'ok' else 'less than 512 MiB headroom'}
    budget = min(budget_mib, 8 if mib < 1024 else 16 if mib < 2048 else 32)
    return {**warm_files(paths,budget),'available_mib':mib,'skipped':None}
