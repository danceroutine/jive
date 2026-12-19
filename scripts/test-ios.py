"""Run local iOS tests on a simulator owned by this invocation."""

import argparse
import json
import os
from pathlib import Path
import signal
import subprocess
import sys
import tempfile
from uuid import UUID


PROJECT = Path(__file__).resolve().parents[1] / "jive.xcodeproj"
DEVICE_TYPE = "com.apple.CoreSimulator.SimDeviceType.iPhone-17-Pro"
SIMCTL = ["xcrun", "simctl"]


def select_runtime(requested):
    inventory = json.loads(subprocess.check_output([*SIMCTL, "list", "runtimes", "--json"]))
    compatible = [
        runtime for runtime in inventory["runtimes"]
        if runtime["isAvailable"]
        and runtime["identifier"].startswith("com.apple.CoreSimulator.SimRuntime.iOS-")
        and any(device["identifier"] == DEVICE_TYPE for device in runtime["supportedDeviceTypes"])
    ]
    if requested:
        compatible = [runtime for runtime in compatible if requested in (runtime["version"], runtime["identifier"])]
    if not compatible:
        raise ValueError(f"Install an iOS simulator runtime for iPhone 17 Pro in Xcode Settings. Requested runtime: {requested or 'latest'}.")
    return max(compatible, key=lambda runtime: tuple(map(int, runtime["version"].split("."))))["identifier"]


def delete_simulator(device):
    command = [*SIMCTL, "delete", device]
    for attempt in range(2):
        try:
            subprocess.run(command, check=True, start_new_session=True, timeout=30)
            print(f"Deleted local test simulator {device}.", flush=True)
            return True
        except (subprocess.CalledProcessError, subprocess.TimeoutExpired, OSError) as error:
            print(f"Simulator cleanup attempt {attempt + 1} failed: {error}", file=sys.stderr)
    print(f"Could not delete local test simulator {device}. Retry with `{' '.join(command)}`.", file=sys.stderr)
    return False


def run_tests(runtime_version, appearance, action, arguments):
    interrupted = None

    def record_signal(signum, _frame):
        nonlocal interrupted
        interrupted = interrupted or signum

    for signum in (signal.SIGINT, signal.SIGTERM, signal.SIGHUP):
        signal.signal(signum, record_signal)

    runtime = select_runtime(runtime_version)
    if interrupted:
        return 128 + interrupted

    # Let simctl finish creating the device so cleanup has its UUID even on interruption.
    device = str(UUID(subprocess.check_output(
        [*SIMCTL, "create", "Jive Local Tests", DEVICE_TYPE, runtime],
        text=True,
        start_new_session=True,
    ).strip())).upper()

    status = 0
    try:
        print(f"Created local test simulator {device}.", flush=True)
        if appearance and not interrupted:
            subprocess.run([*SIMCTL, "bootstatus", device, "-b"], check=True, timeout=180)
            if not interrupted:
                subprocess.run([*SIMCTL, "ui", device, "appearance", appearance], check=True, timeout=30)
        if not interrupted:
            command = [
                "xcrun", "xcodebuild", "-project", str(PROJECT), "-scheme", "jive",
                "-destination", f"platform=iOS Simulator,id={device}",
                # Simulator ad hoc signing embeds the App Group for both the app and extension.
                "-parallel-testing-enabled", "NO",
                *arguments, action,
            ]
            with subprocess.Popen(command, start_new_session=True) as build:
                while not interrupted:
                    try:
                        status = build.wait(timeout=0.25)
                        break
                    except subprocess.TimeoutExpired:
                        pass
                if interrupted and build.poll() is None:
                    try:
                        os.killpg(build.pid, interrupted)
                        build.wait(timeout=10)
                    except ProcessLookupError:
                        build.wait()
                    except subprocess.TimeoutExpired:
                        try:
                            os.killpg(build.pid, signal.SIGKILL)
                        except ProcessLookupError:
                            pass
                        build.wait()
    finally:
        deleted = delete_simulator(device)

    if interrupted:
        return 128 + interrupted
    if status < 0:
        return 128 - status
    return status or (0 if deleted else 1)


def main():
    parser = argparse.ArgumentParser(
        description=__doc__,
        epilog="Additional xcodebuild options such as -only-testing and -resultBundlePath are forwarded.",
        allow_abbrev=False,
    )
    parser.add_argument("--runtime", help="installed iOS version or runtime identifier (defaults to the newest compatible runtime)")
    parser.add_argument("--appearance", choices=["light", "dark"], help="set the disposable simulator's appearance")
    parser.add_argument("--test-without-building", action="store_true", help="reuse existing build products")
    options, arguments = parser.parse_known_args()
    managed_options = {"project", "workspace", "scheme", "destination", "parallel-testing-enabled", "DVTSimulatorSetLocation", "xctestrun"}
    for argument in arguments:
        if argument.startswith("-") and argument.partition("=")[0].lstrip("-") in managed_options:
            parser.error(f"{argument} is managed by the local test runner")

    action = "test-without-building" if options.test_without_building else "test"
    try:
        if options.test_without_building or any(x.split("=")[0] == "-derivedDataPath" for x in arguments):
            return run_tests(options.runtime, options.appearance, action, arguments)
        with tempfile.TemporaryDirectory(prefix="jive-derived-") as derived:
            return run_tests(options.runtime, options.appearance, action, ["-derivedDataPath", derived, *arguments])
    except (subprocess.SubprocessError, ValueError, OSError) as error:
        print(error, file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main())
