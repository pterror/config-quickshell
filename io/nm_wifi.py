"""Create hidden-network and hotspot profiles without putting secrets in arguments."""

import re
import secrets
import time

import dbus

NM = "org.freedesktop.NetworkManager"
NM_PATH = "/org/freedesktop/NetworkManager"
WIFI = "802-11-wireless"


def activate_wifi(request):
    ssid = request["ssid"].encode()
    if not 1 <= len(ssid) <= 32:
        raise ValueError("A network name must contain 1–32 bytes.")
    hotspot = request["action"] == "nm-hotspot"
    security = "WPA2" if hotspot else request["security"]
    password = secrets.token_urlsafe(12) if hotspot else request.get("password", "")
    if security not in ("Open", "WPA2", "WPA3"):
        raise ValueError("Choose an open, WPA2 Personal, or WPA3 Personal network.")
    if security == "WPA2" and not (
        8 <= len(password.encode()) <= 63 or re.fullmatch("[0-9a-fA-F]{64}", password)
    ):
        raise ValueError("Enter a WPA2 passphrase of 8–63 bytes or a 64-digit hex key.")
    if security == "WPA3" and not 1 <= len(password.encode()) <= 63:
        raise ValueError("Enter a WPA3 passphrase of 1–63 bytes.")

    bus = dbus.SystemBus()
    owner = bus.get_name_owner(NM)
    manager = dbus.Interface(bus.get_object(owner, NM_PATH), NM)
    device = manager.GetDeviceByIpIface(request["interface"], timeout=5)
    settings = {
        "connection": {
            "id": request["ssid"],
            "type": WIFI,
            "interface-name": request["interface"],
            "autoconnect": dbus.Boolean(not hotspot),
        },
        WIFI: {
            "ssid": dbus.ByteArray(ssid),
            "mode": "ap" if hotspot else "infrastructure",
            "hidden": dbus.Boolean(not hotspot),
        },
        "ipv4": {"method": "shared" if hotspot else "auto"},
        "ipv6": {"method": "disabled" if hotspot else "auto"},
    }
    if security in ("WPA2", "WPA3"):
        settings[WIFI + "-security"] = {
            "key-mgmt": "wpa-psk" if security == "WPA2" else "sae",
            "psk": password,
        }
    profile, active, _ = manager.AddAndActivateConnection2(
        settings, device, "/", {"persist": "memory"}, timeout=15
    )
    saved = dbus.Interface(bus.get_object(owner, profile), NM + ".Settings.Connection")
    properties = dbus.Interface(bus.get_object(owner, active), "org.freedesktop.DBus.Properties")
    try:
        deadline = time.monotonic() + 32
        while time.monotonic() < deadline:
            state = properties.Get(NM + ".Connection.Active", "State", timeout=4)
            if state == 2:
                break
            if state == 4:
                raise ValueError("NetworkManager could not activate the connection.")
            time.sleep(0.5)
        else:
            raise ValueError("NetworkManager timed out while activating the connection.")
    except (ValueError, dbus.DBusException):
        saved.Delete(timeout=5)
        raise

    result = {"credential": password} if hotspot else {}
    try:
        saved.Save(timeout=5)
    except dbus.DBusException:
        result["notice"] = "The connection is active. NetworkManager did not allow saving the profile."
    return result
