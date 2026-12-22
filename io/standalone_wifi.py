"""Talk to standalone wpa_supplicant through its local control socket."""

import hashlib
import json
import os
from pathlib import Path
import re
import socket
import subprocess
import sys
import tempfile
import time


def signal_percent(dbm):
    return max(0, min(100, 2 * (int(dbm) + 100)))


def decode_ssid(value):
    raw = value.encode("utf-8", "surrogateescape")
    escapes = {b"n": b"\n", b"r": b"\r", b"t": b"\t", b"e": b"\x1b"}
    return re.sub(
        rb"\\(?:x([0-9a-fA-F]{2})|([\\\"nret]))",
        lambda m: bytes.fromhex(m[1].decode()) if m[1] else escapes.get(m[2], m[2]),
        raw,
    ).decode("utf-8", "replace")


class Supplicant:
    def __init__(self, path):
        self.path = path

    def call(self, command):
        runtime = os.environ.get("XDG_RUNTIME_DIR", "/tmp")
        with tempfile.TemporaryDirectory(prefix="qs-wifi-", dir=runtime) as directory:
            with socket.socket(socket.AF_UNIX, socket.SOCK_DGRAM) as client:
                client.settimeout(2)
                client.bind(str(Path(directory) / "ctrl"))
                client.connect(str(self.path))
                client.send(command.encode())
                return client.recv(65536).decode("utf-8", "surrogateescape").rstrip("\n")

    def require(self, command, message):
        if self.call(command) != "OK":
            raise ValueError(message)

    def state(self):
        return dict(line.split("=", 1) for line in self.call("STATUS").split("\n") if "=" in line)

    def saved(self):
        saved = []
        for line in self.call("LIST_NETWORKS").split("\n")[1:]:
            fields = line.split("\t", 3)
            if len(fields) == 4 and fields[0].isdecimal() and "[P2P-PERSISTENT]" not in fields[3]:
                saved.append(dict(id=int(fields[0]), ssid=decode_ssid(fields[1]), flags=fields[3]))
        return saved

    def radio(self):
        radios = list((Path("/sys/class/net") / self.path.name / "phy80211").glob("rfkill[0-9]*"))
        if len(radios) != 1:
            return None
        radio = radios[0]
        try:
            return dict(index=int(radio.name.removeprefix("rfkill")), hard=(radio / "hard").read_text().strip() == "1",
                        soft=(radio / "soft").read_text().strip() == "1")
        except (OSError, ValueError):
            return None

    def status(self):
        state = self.state()
        saved = self.saved()
        networks = {}
        for line in self.call("SCAN_RESULTS").split("\n")[1:]:
            fields = line.split("\t", 4)
            if len(fields) != 5 or not fields[4]:
                continue
            _, _, dbm, flags, ssid = fields
            if not dbm.lstrip("-").isdigit():
                continue
            if "EAP" in flags or "OWE" in flags or "WEP" in flags:
                security = "Unsupported"
            elif "SAE" in flags and "PSK" not in flags:
                security = "WPA3"
            elif "PSK" in flags:
                security = "WPA2"
            elif "WPA" in flags or "RSN" in flags or "PRIVACY" in flags:
                security = "Unsupported"
            else:
                security = "Open"
            ssid = decode_ssid(ssid)
            key = (ssid, security)
            strength = signal_percent(dbm)
            if key not in networks or networks[key]["strength"] < strength:
                networks[key] = dict(ssid=ssid, security=security, strength=strength)
        connected = state.get("wpa_state") == "COMPLETED"
        signal = re.search(r"^RSSI=(-?\d+)$", self.call("SIGNAL_POLL"), re.M) if connected else None
        return dict(
            interface=self.path.name,
            backend="wpa_supplicant",
            radio=self.radio(),
            connected=connected,
            ssid=decode_ssid(state.get("ssid", "")),
            ip=state.get("ip_address", ""),
            strength=signal_percent(signal[1]) if signal else 0,
            networks=list(networks.values()),
            saved=saved,
        )

    def join(self, request):
        ssid = request["ssid"].encode()
        security = request["security"]
        password = request.get("password", "")
        if not 1 <= len(ssid) <= 32:
            raise ValueError("A network name must contain 1–32 bytes.")
        if security not in ("Open", "WPA2", "WPA3"):
            raise ValueError("Choose an open, WPA2 Personal, or WPA3 Personal network.")
        if security == "WPA2" and not (
            8 <= len(password.encode()) <= 63 or re.fullmatch("[0-9a-fA-F]{64}", password)
        ):
            raise ValueError("Enter a WPA2 passphrase of 8–63 bytes or a 64-digit hex key.")
        if security == "WPA3" and not 1 <= len(password.encode()) <= 63:
            raise ValueError("Enter a WPA3 passphrase of 1–63 bytes.")
        previous = next((profile["id"] for profile in self.saved() if "[CURRENT]" in profile["flags"]), None)
        network_id = self.call("ADD_NETWORK")
        if not network_id.isdecimal():
            raise ValueError("The supplicant could not add a network.")
        try:
            settings = {"ssid": ssid.hex(), "key_mgmt": {
                "Open": "NONE", "WPA2": "WPA-PSK", "WPA3": "SAE",
            }[security]}
            if request.get("hidden"):
                settings["scan_ssid"] = "1"
            if security == "WPA2":
                settings["psk"] = password if len(password) == 64 else hashlib.pbkdf2_hmac(
                    "sha1", password.encode(), ssid, 4096, 32
                ).hex()
            if security == "WPA3":
                settings["ieee80211w"] = "2"
                settings["sae_password"] = password.encode().hex()
            for key, value in settings.items():
                self.require(f"SET_NETWORK {network_id} {key} {value}", "The supplicant rejected the network settings.")
            self.connect(int(network_id), wait=True)
        except (ValueError, OSError):
            self.call(f"REMOVE_NETWORK {network_id}")
            if previous is not None:
                self.call("REASSOCIATE")
            raise
        return self.persist()

    def connect(self, network_id, wait=False):
        previous = self.saved()
        self.require(f"SELECT_NETWORK {network_id}", "The supplicant could not select the network.")
        try:
            if wait:
                deadline = time.monotonic() + 19
                while time.monotonic() < deadline:
                    state = self.state()
                    if state.get("id") == str(network_id) and state.get("wpa_state") == "COMPLETED":
                        return
                    time.sleep(0.5)
                raise ValueError("Wi-Fi authentication did not complete. Check the password and signal.")
        finally:
            for profile in previous:
                if profile["id"] != network_id and "[DISABLED]" not in profile["flags"]:
                    self.call(f"ENABLE_NETWORK {profile['id']} no-connect")

    def persist(self):
        if self.call("SAVE_CONFIG") != "OK":
            return "Changes apply to this session. The supplicant did not allow saving its configuration."
        return ""


def available_managers():
    # Avoid touching supplicant interfaces belonging to another network manager.
    try:
        bus = subprocess.run(
            ["busctl", "--system", "--no-pager", "--no-legend", "--acquired", "list"],
            capture_output=True, text=True, timeout=3,
        )
    except (OSError, subprocess.TimeoutExpired):
        return None
    if bus.returncode:
        return None
    return {line.split()[0] for line in bus.stdout.splitlines() if line.strip()}


def standalone_supplicants():
    control_dir = Path(os.environ.get("QUICKSHELL_WPA_CTRL_DIR", "/run/wpa_supplicant"))
    return {path.name: Supplicant(path) for path in control_dir.glob("*") if path.is_socket() and path.name != "global"}


def main():
    request = json.loads(sys.stdin.readline())
    managers = available_managers()
    result = {"adapters": []}
    action = request["action"]
    if action in ("nm-join", "nm-hotspot"):
        try:
            from nm_wifi import activate_wifi, dbus
        except ImportError:
            result["error"] = "Install Python D-Bus to create hidden connections and hotspots."
        else:
            try:
                result.update(activate_wifi(request))
            except (dbus.DBusException, ValueError) as error:
                result["error"] = str(error)
        print(json.dumps(result))
        return
    if managers is None or "org.freedesktop.NetworkManager" in managers:
        if action != "status":
            result["error"] = "The standalone network manager is unavailable."
        print(json.dumps(result))
        return
    if managers & {"net.connman", "net.connman.iwd"}:
        try:
            if "net.connman" in managers:
                from connman_wifi import Connman as Backend, dbus
            else:
                from iwd_wifi import Iwd as Backend, dbus
        except ImportError:
            result["diagnostic"] = "Install Python D-Bus and PyGObject to manage standalone iwd or ConnMan."
        else:
            try:
                result["adapters"] = Backend().request(request)
            except (dbus.DBusException, ValueError) as error:
                result["error" if action != "status" else "diagnostic"] = str(error)
        print(json.dumps(result))
        return
    supplicants = standalone_supplicants()
    if action != "status":
        try:
            adapter = supplicants.get(request["interface"])
            if adapter is None:
                raise ValueError("The standalone Wi-Fi adapter is unavailable.")
            if action == "scan":
                adapter.require("SCAN", "A Wi-Fi scan could not start.")
                time.sleep(1.5)
            elif action == "join":
                result["notice"] = adapter.join(request)
            elif action == "power":
                radio = adapter.radio()
                if radio is None or radio["hard"]:
                    raise ValueError("This Wi-Fi radio cannot be toggled in software.")
                command = "unblock" if request["powered"] else "block"
                result_code = subprocess.run(["rfkill", command, str(radio["index"])],
                                             capture_output=True, text=True, timeout=4)
                if result_code.returncode:
                    raise ValueError("The system did not allow changing this Wi-Fi radio.")
            elif action == "disconnect":
                adapter.require("DISCONNECT", "The supplicant could not disconnect.")
            elif action in ("connect", "forget"):
                network_id = int(request["id"])
                if action == "connect":
                    adapter.connect(network_id)
                else:
                    adapter.require(f"REMOVE_NETWORK {network_id}", "The saved network could not be removed.")
                    result["notice"] = adapter.persist()
        except (ValueError, OSError, subprocess.TimeoutExpired) as error:
            result["error"] = str(error)
    for adapter in supplicants.values():
        try:
            result["adapters"].append(adapter.status())
        except OSError:
            continue
    print(json.dumps(result))


if __name__ == "__main__":
    main()
