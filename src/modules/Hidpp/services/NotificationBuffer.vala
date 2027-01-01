namespace Mousa.Hidpp {

// Transporte que guarda las notificaciones que llegan mientras se espera la
// respuesta a una petición, para que no se pierdan. Permite que un solo hilo
// atienda a todos los dispositivos de un nodo.
public class NotificationBuffer : Object, HidppTransport {
	private const uint MAX_PENDING = 256;

	private HidppTransport inner;
	private Queue<Bytes> pending = new Queue<Bytes>();

	public NotificationBuffer(HidppTransport inner) {
		this.inner = inner;
	}

	public string describe { owned get { return this.inner.describe; } }
	public bool closed { get { return this.inner.closed; } }

	public bool write_frame(uint8[] frame) {
		return this.inner.write_frame(frame);
	}

	public uint8[]? read_frame(int timeout_ms) {
		uint8[]? frame = this.inner.read_frame(timeout_ms);
		if (frame != null && is_notification(frame)) {
			if (this.pending.length >= MAX_PENDING) {
				this.pending.pop_head();
			}
			this.pending.push_tail(new Bytes(frame));
		}
		return frame;
	}

	public void drain() {
		while (this.read_frame(0) != null) {
		}
	}

	// Siguiente notificación (trama completa), guardada o recién llegada.
	public uint8[]? next_notification(int timeout_ms) {
		if (this.pending.is_empty()) {
			this.read_frame(timeout_ms);
		}
		Bytes? bytes = this.pending.pop_head();
		return bytes != null ? bytes.get_data() : null;
	}

	private static bool is_notification(uint8[] f) {
		if (f.length < 4 || (f[0] != 0x10 && f[0] != 0x11)) {
			return false;
		}
		// HID++ 1.0: 0x40-0x7F. HID++ 2.0: software_id 0 en la feature.
		return f[2] < 0x40 ? (f[3] & 0x0F) == 0 : f[2] < 0x80;
	}
}

}
