"""Manage Wi-Fi through ConnMan's technology and service interfaces."""

import dbus
import dbus.service
from dbus.mainloop.glib import DBusGMainLoop
from gi.repository import GLib

CONNMAN = "net.connman"
AGENT_PATH = "/org/quickshell/ConnmanAgent"


class Canceled(dbus.DBusException):
    _dbus_error_name = CONNMAN + ".Agent.Error.Canceled"


class PasswordAgent(dbus.service.Object):
    def __init__(self, bus, owner, service, password):
        super().__init__(bus, AGENT_PATH)
        self.owner = owner
        self.service = service
        self.password = password

    @dbus.service.method(CONNMAN + ".Agent", in_signature="oa{sv}", out_signature="a{sv}", sender_keyword="sender")
    def RequestInput(self, service, fields, sender):
        if sender != self.owner or service != self.service or "Passphrase" not in fields:
            raise Canceled("No credentials were supplied for this request.")
        return {"Passphrase": self.password}

    @dbus.service.method(CONNMAN + ".Agent", in_signature="os", out_signature="")
    def ReportError(self, service, error):
        pass

    @dbus.service.method(CONNMAN + ".Agent", in_signature="", out_signature="")
    def Release(self):
        pass

    @dbus.service.method(CONNMAN + ".Agent", in_signature="", out_signature="")
    def Cancel(self):
        pass


class Connman:
    def __init__(self):
        DBusGMainLoop(set_as_default=True)
        self.bus = dbus.SystemBus()
        self.owner = self.bus.get_name_owner(CONNMAN)
        self.manager = self.proxy("/", "Manager")

    def proxy(self, path, interface):
        return dbus.Interface(self.bus.get_object(self.owner, path), CONNMAN + "." + interface)

    def request(self, request):
        technology = next(((path, props) for path, props in self.manager.GetTechnologies(timeout=5)
                           if props.get("Type") == "wifi"), None)
        if not technology:
            return []
        path, tech = technology
        services = self.services()
        action = request["action"]
        if action == "power":
            self.proxy(path, "Technology").SetProperty("Powered", dbus.Boolean(request["powered"]), timeout=8)
            tech = dict(self.manager.GetTechnologies(timeout=5)).get(path, tech)
        elif action == "scan":
            self.proxy(path, "Technology").Scan(timeout=25)
        elif action in ("join", "connect", "disconnect", "forget"):
            service_path = request.get("path") or request.get("id")
            if service_path not in services:
                raise ValueError("That ConnMan network is unavailable. Scan again and retry.")
            service = self.proxy(service_path, "Service")
            if action in ("join", "connect"):
                self.connect(service, service_path, request.get("password"))
            elif action == "disconnect":
                service.Disconnect(timeout=10)
            else:
                service.Remove(timeout=10)
        if action != "status":
            services = self.services()

        networks, saved = [], []
        connected = None
        for service_path, props in services.items():
            active = props.get("State") in ("ready", "online")
            if active:
                connected = props
            security = props.get("Security", [])
            kind = "WPA Personal" if "psk" in security or "sae" in security else "Open" if "none" in security else "Unsupported"
            if props.get("Favorite"):
                saved.append(dict(id=str(service_path), ssid=str(props["Name"]), flags="[CURRENT]" if active else ""))
            if props.get("Strength", 0) > 0:
                networks.append(dict(path=str(service_path), ssid=str(props["Name"]), security=kind,
                                     strength=int(props["Strength"]), saved=bool(props.get("Favorite"))))
        current = connected or {}
        return [dict(
            interface=str(current.get("Ethernet", {}).get("Interface", "")),
            backend="ConnMan", powered=bool(tech.get("Powered")), connected=bool(connected),
            ssid=str(current.get("Name", "")), strength=int(current.get("Strength", 0)),
            ip=str(current.get("IPv4", {}).get("Address", "")), networks=networks, saved=saved,
        )]

    def services(self):
        return {path: props for path, props in self.manager.GetServices(timeout=6)
                if props.get("Type") == "wifi" and props.get("Name")}

    def connect(self, service, service_path, password):
        agent = PasswordAgent(self.bus, self.owner, service_path, password) if password else None
        loop = GLib.MainLoop()
        failure = None

        def completed(error=None):
            nonlocal failure
            failure = error
            loop.quit()

        if agent:
            self.manager.RegisterAgent(AGENT_PATH, timeout=5)
        try:
            service.Connect(reply_handler=completed, error_handler=completed, timeout=55)
            loop.run()
        finally:
            if agent:
                self.manager.UnregisterAgent(AGENT_PATH, timeout=5)
        if failure:
            raise failure
