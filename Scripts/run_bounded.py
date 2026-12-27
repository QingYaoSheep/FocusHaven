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
    parser.add_argument("--interrupt-after", type=float, default=None,
                        help="send SIGINT to the command group after this recording interval, then bound finalization")
    parser.add_argument("seconds", type=float)
    parser.add_argument("command", nargs=argparse.REMAINDER)
    args = parser.parse_args()
    if not math.isfinite(args.seconds) or args.seconds <= 0 or not args.command:
        parser.error("positive finite timeout and command required")
    if args.interrupt_after is not None and (
        not math.isfinite(args.interrupt_after) or not 0 < args.interrupt_after < args.seconds
    ):
        parser.error("interrupt interval must be finite, positive and shorter than total timeout")
    try:
        process = subprocess.Popen(args.command, start_new_session=True)
    except OSError as exc:
        print(f"Could not start host command: {exc}", file=sys.stderr)
        return 127
    if args.interrupt_after is not None:
        # Cancellation of this CI wrapper must not leave a child in its
        # independent session recording for the remainder of the job.
        def cancelled(signum, _frame):
            try:
                os.killpg(process.pid, signal.SIGKILL)
            except ProcessLookupError:
                pass
            try:
                process.wait(timeout=2)
            except subprocess.TimeoutExpired:
                pass
            raise SystemExit(128 + signum)
        signal.signal(signal.SIGTERM,cancelled)
        signal.signal(signal.SIGINT,cancelled)
    try:
        if args.interrupt_after is None:
            result = process.wait(timeout=args.seconds)
        else:
            # Foreground wrapper, separate command process group. Bash
            # asynchronous lists can inherit ignored SIGINT; the real
            # recorder instead receives a bounded, deliberate group signal.
            try:
                result = process.wait(timeout=args.interrupt_after)
            except subprocess.TimeoutExpired:
                try:
                    os.killpg(process.pid, signal.SIGINT)
                except ProcessLookupError:
                    pass
                result = process.wait(timeout=args.seconds - args.interrupt_after)
                # A graceful interrupt may report 130/-SIGINT. The caller
                # independently verifies that a real finalized movie exists.
                try:
                    os.killpg(process.pid, signal.SIGKILL)
                except ProcessLookupError:
                    pass
                return 0 if result in (0, 130, -signal.SIGINT) else (result if result >= 0 else 128-result)
            else:
                # A recorder that exited before its capture interval cannot
                # supply the intended motion proof, even on exit status zero.
                try:
                    os.killpg(process.pid, signal.SIGKILL)
                except ProcessLookupError:
                    pass
                print("Host recording command exited before requested capture interval",file=sys.stderr,flush=True)
                return result if result>0 else 125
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
