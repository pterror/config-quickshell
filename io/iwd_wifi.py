"""Manage iwd station interfaces and provide user-requested PSKs over D-Bus."""

import dbus
import dbus.service
from dbus.mainloop.glib import DBusGMainLoop
from gi.repository import GLib

IWD = "net.connman.iwd"
AGENT_PATH = "/org/quickshell/IwdAgent"
DEVICE = IWD + ".Device"
STATION = IWD + ".Station"
NETWORK = IWD + ".Network"
KNOWN = IWD + ".KnownNetwork"


class Canceled(dbus.DBusException):
    _dbus_error_name = IWD + ".Agent.Error.Canceled"


class PasswordAgent(dbus.service.Object):
    def __init__(self, bus, owner, network_paths, password):
        super().__init__(bus, AGENT_PATH)
        self.owner = owner
        self.network_paths = network_paths
        self.password = password

    @dbus.service.method(IWD + ".Agent", in_signature="o", out_signature="s", sender_keyword="sender")
    def RequestPassphrase(self, network, sender):
        if sender != self.owner or network not in self.network_paths or not self.password:
            raise Canceled("No password was supplied for this network.")
        return self.password

    @dbus.service.method(IWD + ".Agent", in_signature="", out_signature="")
    def Release(self):
        pass

    @dbus.service.method(IWD + ".Agent", in_signature="s", out_signature="")
    def Cancel(self, reason):
        pass


class Iwd:
    def __init__(self):
        DBusGMainLoop(set_as_default=True)
        self.bus = dbus.SystemBus()
        self.owner = self.bus.get_name_owner(IWD)

    def proxy(self, path, interface):
        return dbus.Interface(self.bus.get_object(self.owner, path), interface)

    def objects(self):
        return self.proxy("/", "org.freedesktop.DBus.ObjectManager").GetManagedObjects(timeout=4)

    def request(self, request):
        entries = self.objects()
        action = request["action"]
        if action != "status":
            path = next((path for path, interfaces in entries.items()
                         if interfaces.get(DEVICE, {}).get("Name") == request["interface"]), None)
            if not path:
                raise ValueError("The iwd device is unavailable.")
            self.change(entries, path, request)
            entries = self.objects()
        return [self.status(entries, path) for path, interfaces in entries.items()
                if interfaces.get(DEVICE, {}).get("Mode") == "station"]

    def status(self, entries, path):
        interfaces = entries[path]
        device = interfaces[DEVICE]
        station = interfaces.get(STATION)
        ordered = self.proxy(path, STATION).GetOrderedNetworks(timeout=4) if station is not None else []
        saved = [
            dict(id=str(known_path), ssid=str(props[KNOWN]["Name"]),
                 flags="[CURRENT]" if station and
                 entries.get(station.get("ConnectedNetwork"), {}).get(NETWORK, {}).get("KnownNetwork") == known_path else "")
            for known_path, props in entries.items() if KNOWN in props
        ]
        networks = []
        connected = False
        ssid = ""
        strength = 0
        for net_path, signal in ordered:
            net = entries.get(net_path, {}).get(NETWORK)
            if not net:
                continue
            security = {"open": "Open", "psk": "WPA Personal"}.get(net["Type"], "Unsupported")
            level = max(0, min(100, round(2 * (int(signal) / 100 + 100))))
            networks.append(dict(ssid=str(net["Name"]), security=security, strength=level, path=str(net_path),
                                 saved=bool(net.get("KnownNetwork"))))
            if net["Connected"]:
                connected, ssid, strength = True, str(net["Name"]), level
        return dict(interface=str(device["Name"]), backend="iwd", powered=bool(device["Powered"]),
                    connected=connected, ssid=ssid, strength=strength, networks=networks, saved=saved)

    def change(self, entries, path, request):
        action = request["action"]
        station = self.proxy(path, STATION)
        if action == "power":
            self.proxy(path, "org.freedesktop.DBus.Properties").Set(
                DEVICE, "Powered", dbus.Boolean(request["powered"]), timeout=5)
        elif action == "scan":
            station.Scan(timeout=5)
        elif action == "disconnect":
            station.Disconnect(timeout=10)
        elif action == "forget":
            known_path = request["id"]
            if KNOWN not in entries.get(known_path, {}):
                raise ValueError("That iwd profile is no longer saved.")
            self.proxy(known_path, KNOWN).Forget(timeout=5)
        elif action in ("join", "connect"):
            candidates = [net_path for net_path, _ in station.GetOrderedNetworks(timeout=5)]
            if request.get("hidden"):
                ssid = request["ssid"]
                if not 1 <= len(ssid.encode()) <= 32:
                    raise ValueError("A network name must contain 1–32 bytes.")
                network_path = path + "/" + ssid.encode().hex()
                self.connect(station.ConnectHiddenNetwork, [ssid],
                             {network_path + "_psk"}, request.get("password"))
                return
            network_path = request.get("path")
            if not network_path:
                network_path = next((net for net in candidates
                                     if entries.get(net, {}).get(NETWORK, {}).get("KnownNetwork") == request["id"]), None)
            if network_path not in candidates:
                raise ValueError("This Wi-Fi network is out of range. Scan again and retry.")
            self.connect(self.proxy(network_path, NETWORK).Connect, [],
                         {network_path}, request.get("password"))

    def connect(self, method, args, paths, password):
        manager = self.proxy("/net/connman/iwd", IWD + ".AgentManager")
        agent = PasswordAgent(self.bus, self.owner, paths, password) if password else None
        loop = GLib.MainLoop()
        failure = None

        def completed(error=None):
            nonlocal failure
            failure = error
            loop.quit()

        if agent:
            manager.RegisterAgent(AGENT_PATH, timeout=4)
        try:
            method(*args, reply_handler=completed, error_handler=completed, timeout=40)
            loop.run()
        finally:
            if agent:
                manager.UnregisterAgent(AGENT_PATH, timeout=4)
        if failure:
            raise failure
