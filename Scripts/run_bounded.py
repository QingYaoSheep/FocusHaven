#!/usr/bin/env python3
"""Run a simulator-host diagnostic command with a real, bounded lifetime.

No shell evaluation. A timeout kills this host command's process group (not
the simulator itself) and returns 124. Output goes to the caller's original
streams, including partial diagnostic output; the caller cannot treat failure
as successful test evidence.
"""
import argparse
import math
import os
import signal
import subprocess
import sys


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("seconds", type=float)
    parser.add_argument("command", nargs=argparse.REMAINDER)
    args = parser.parse_args()
    if not math.isfinite(args.seconds) or args.seconds <= 0 or not args.command:
        parser.error("positive finite timeout and command required")
    try:
        process = subprocess.Popen(args.command, start_new_session=True)
    except OSError as exc:
        print(f"Could not start host command: {exc}", file=sys.stderr)
        return 127
    try:
        result = process.wait(timeout=args.seconds)
    except subprocess.TimeoutExpired:
        # A separate POSIX session keeps the caller and simulator service
        # outside this process group. Kill even a stuck child of the command.
        try:
            os.killpg(process.pid, signal.SIGKILL)
        except ProcessLookupError:
            pass
        try:
            process.wait(timeout=2)
        except subprocess.TimeoutExpired:
            # Do not turn an uninterruptible host syscall into another
            # unbounded wait; the surrounding simulator job owns cleanup.
            pass
        print(f"Host command exceeded {args.seconds:g}s: {args.command[0]}", file=sys.stderr, flush=True)
        return 124
    return result if result >= 0 else 128 - result


if __name__ == "__main__":
    sys.exit(main())
