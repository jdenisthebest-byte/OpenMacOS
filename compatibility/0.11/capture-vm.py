#!/usr/bin/env python3
"""Capture the OpenMac framebuffer through QEMU's local QMP pipes."""

import argparse
import errno
import json
import os
from pathlib import Path
import select
import time


def request(commands, replies, command, **arguments):
    os.write(commands, json.dumps(
        {"execute": command, "arguments": arguments, "id": command}
    ).encode() + b"\n")
    deadline = time.monotonic() + 5
    data = bytearray()
    while time.monotonic() < deadline:
        if not select.select([replies], [], [], max(0, deadline - time.monotonic()))[0]:
            break
        chunk = os.read(replies, 65536)
        if not chunk:
            break
        data.extend(chunk)
        while b"\n" in data:
            line, rest = data.split(b"\n", 1)
            data = bytearray(rest)
            if line.strip():
                reply = json.loads(line)
                if reply.get("id") == command:
                    if "error" in reply:
                        raise RuntimeError(reply["error"])
                    return
    raise TimeoutError(f"QEMU did not acknowledge {command}")


def capture(prefix, output):
    commands = os.open(str(prefix) + ".in", os.O_WRONLY | os.O_NONBLOCK)
    try:
        replies = os.open(str(prefix) + ".out", os.O_RDONLY | os.O_NONBLOCK)
        try:
            for command, arguments in (("qmp_capabilities", {}), ("screendump", {"filename": str(output.resolve())})):
                try:
                    request(commands, replies, command, **arguments)
                except RuntimeError as error:
                    # Capabilities may already be enabled after an earlier capture on this connection.
                    if command != "qmp_capabilities" or "already" not in str(error).lower():
                        raise
        finally:
            os.close(replies)
    finally:
        os.close(commands)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("prefix", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    if not args.output.parent.is_dir() or args.output.exists():
        parser.error("expected a new file inside an existing output directory")
    try:
        capture(args.prefix, args.output)
    except OSError as error:
        if error.errno == errno.ENXIO:
            parser.error("the QEMU monitor is unavailable")
        raise
