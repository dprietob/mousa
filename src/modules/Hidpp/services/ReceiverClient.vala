namespace Mousa.Hidpp {

// Registros HID++ 1.0 del propio receptor (dispositivo 0xFF).
public class ReceiverClient : Object {
	// Notificación de conexión o desconexión de un dispositivo emparejado:
	// [0x10, slot, 0x41, protocolo, flags, wpid(2)].
	public const uint8 CONNECTION_NOTIFICATION = 0x41;
	private const uint8 LINK_LOST = 0x40;

	private const uint8 READ_REGISTER = 0x81;
	private const uint8 WRITE_REGISTER = 0x80;
	private const uint8 REGISTER_NOTIFICATIONS = 0x00;
	private const uint8 WIRELESS_NOTIFICATIONS = 0x01; // en el segundo byte

	private HidppTransport transport;

	public ReceiverClient(HidppTransport transport) {
		this.transport = transport;
	}

	// Un receptor expone varias interfaces y solo una habla HID++. Responde
	// él mismo, así que no depende de que haya algún dispositivo despierto.
	public bool responds() {
		for (int attempt = 0; attempt < 3; attempt++) {
			if (this.request(READ_REGISTER, { 0, 0, 0 }) != null) {
				return true;
			}
			if (this.transport.closed) {
				break;
			}
		}
		return false;
	}

	// Pide los avisos de conexión conservando los que ya estén activos.
	// Insiste porque el receptor puede perder alguna petición si está ocupado.
	public bool enable_connection_notifications() {
		for (int attempt = 0; attempt < 3 && !this.transport.closed; attempt++) {
			if (this.try_enable_notifications()) {
				return true;
			}
		}
		return false;
	}

	private bool try_enable_notifications() {
		uint8[]? flags = this.request(READ_REGISTER, { 0, 0, 0 });
		if (flags == null) {
			return false;
		}
		if ((flags[1] & WIRELESS_NOTIFICATIONS) != 0) {
			return true;
		}
		flags[1] |= WIRELESS_NOTIFICATIONS;
		return this.request(WRITE_REGISTER, flags) != null;
	}

	public static bool is_link_up(uint8 flags) {
		return (flags & LINK_LOST) == 0;
	}

	// Devuelve los tres bytes del registro, o null.
	private uint8[]? request(uint8 operation, uint8[] data, int timeout_ms = 500) {
		this.transport.drain();
		if (!this.transport.write_frame({
			0x10, 0xFF, operation, REGISTER_NOTIFICATIONS, data[0], data[1], data[2]
		})) {
			return null;
		}
		int64 deadline = GLib.get_monotonic_time() + (int64) timeout_ms * 1000;
		while (!this.transport.closed) {
			int64 remaining = deadline - GLib.get_monotonic_time();
			if (remaining <= 0) {
				break;
			}
			uint8[]? f = this.transport.read_frame((int) (remaining / 1000) + 1);
			if (f != null && f.length >= 7 && f[0] == 0x10 && f[1] == 0xFF
				&& f[2] == operation && f[3] == REGISTER_NOTIFICATIONS) {
				return { f[4], f[5], f[6] };
			}
		}
		return null;
	}
}

}
