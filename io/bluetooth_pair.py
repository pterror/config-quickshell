"""BlueZ agent scoped to a single, user-initiated pairing request."""

import json
import sys


def emit(**event):
    print(json.dumps(event), flush=True)


try:
    import dbus
    import dbus.service
    from dbus.mainloop.glib import DBusGMainLoop
    from gi.repository import GLib
except ImportError:
    emit(type="unavailable")
    sys.exit(1)


BLUEZ = "org.bluez"
AGENT = BLUEZ + ".Agent1"
AGENT_PATH = "/org/quickshell/PairingAgent"


class Rejected(dbus.DBusException):
    _dbus_error_name = BLUEZ + ".Error.Rejected"


class PairingAgent(dbus.service.Object):
    def __init__(self, bus, device_path):
        super().__init__(bus, AGENT_PATH)
        self.bluez_owner = bus.get_name_owner(BLUEZ)
        self.device_path = device_path
        self.pending = None

    def check(self, device, sender):
        if sender != self.bluez_owner or device != self.device_path:
            raise Rejected("This request does not belong to the selected device.")

    def prompt(self, kind, reply, reject, **details):
        if self.pending:
            reject(Rejected("Another pairing prompt is already open."))
            return
        self.pending = kind, reply, reject
        emit(type=kind, **details)

    def answer(self, message):
        if not self.pending:
            return
        kind, reply, reject = self.pending
        self.pending = None
        if not message.get("accept"):
            reject(Rejected("Pairing rejected by the user."))
            return
        value = message.get("value", "")
        if kind == "pin":
            if not 1 <= len(value) <= 16 or not value.isprintable():
                reject(Rejected("Invalid PIN."))
            else:
                reply(value)
        elif kind == "passkey":
            if not value.isascii() or not value.isdecimal() or len(value) > 6:
                reject(Rejected("Invalid passkey."))
            else:
                reply(dbus.UInt32(int(value)))
        else:
            reply()

    @dbus.service.method(AGENT, in_signature="o", out_signature="s",
                         async_callbacks=("reply", "reject"), sender_keyword="sender")
    def RequestPinCode(self, device, reply, reject, sender):
        self.check(device, sender)
        self.prompt("pin", reply, reject)

    @dbus.service.method(AGENT, in_signature="o", out_signature="u",
                         async_callbacks=("reply", "reject"), sender_keyword="sender")
    def RequestPasskey(self, device, reply, reject, sender):
        self.check(device, sender)
        self.prompt("passkey", reply, reject)

    @dbus.service.method(AGENT, in_signature="ou", out_signature="",
                         async_callbacks=("reply", "reject"), sender_keyword="sender")
    def RequestConfirmation(self, device, passkey, reply, reject, sender):
        self.check(device, sender)
        self.prompt("confirm", reply, reject, code=f"{passkey:06d}")

    @dbus.service.method(AGENT, in_signature="o", out_signature="",
                         async_callbacks=("reply", "reject"), sender_keyword="sender")
    def RequestAuthorization(self, device, reply, reject, sender):
        self.check(device, sender)
        self.prompt("authorize", reply, reject)

    @dbus.service.method(AGENT, in_signature="os", out_signature="", sender_keyword="sender")
    def DisplayPinCode(self, device, pincode, sender):
        self.check(device, sender)
        emit(type="display", code=str(pincode))

    @dbus.service.method(AGENT, in_signature="ouq", out_signature="", sender_keyword="sender")
    def DisplayPasskey(self, device, passkey, entered, sender):
        self.check(device, sender)
        emit(type="display", code=f"{passkey:06d}", entered=int(entered))

    @dbus.service.method(AGENT, in_signature="os", out_signature="", sender_keyword="sender")
    def AuthorizeService(self, device, uuid, sender):
        self.check(device, sender)
        raise Rejected("Use a separate connection request to access services.")

    @dbus.service.method(AGENT, in_signature="", out_signature="", sender_keyword="sender")
    def Cancel(self, sender):
        self.check(self.device_path, sender)
        self.answer({"accept": False})
        emit(type="waiting")

    @dbus.service.method(AGENT, in_signature="", out_signature="", sender_keyword="sender")
    def Release(self, sender):
        self.Cancel(sender)


def pair(device_path):
    DBusGMainLoop(set_as_default=True)
    bus = dbus.SystemBus()
    agent = PairingAgent(bus, device_path)
    manager = dbus.Interface(bus.get_object(agent.bluez_owner, "/org/bluez"), BLUEZ + ".AgentManager1")
    device = dbus.Interface(bus.get_object(agent.bluez_owner, device_path), BLUEZ + ".Device1")
    loop = GLib.MainLoop()
    result = 1

    def complete(error=None):
        nonlocal result
        if error:
            emit(type="error", message=error.get_dbus_message())
        else:
            result = 0
            emit(type="paired")
        loop.quit()

    def cancel():
        agent.answer({"accept": False})
        device.CancelPairing(reply_handler=lambda: None, error_handler=lambda error: None)
        return GLib.SOURCE_REMOVE

    def input_ready(source, condition):
        line = source.readline() if condition & GLib.IO_IN else ""
        if not line:
            return cancel()
        message = json.loads(line)
        if message.get("cancel"):
            return cancel()
        agent.answer(message)
        return GLib.SOURCE_CONTINUE

    manager.RegisterAgent(AGENT_PATH, "KeyboardDisplay")
    try:
        GLib.io_add_watch(sys.stdin, GLib.PRIORITY_DEFAULT, GLib.IO_IN | GLib.IO_HUP, input_ready)
        device.Pair(reply_handler=complete, error_handler=complete, timeout=65)
        loop.run()
    finally:
        manager.UnregisterAgent(AGENT_PATH)
    return result


if __name__ == "__main__":
    try:
        sys.exit(pair(sys.argv[1]))
    except dbus.DBusException as error:
        emit(type="error", message=error.get_dbus_message())
        sys.exit(1)
