/*
 * Transporte y cliente HID++ 2.0 escritos desde cero.
 *
 * Formato de trama (Logitech HID++ sobre hidraw):
 *   byte 0    : report id (0x10 = corto, 7 bytes; 0x11 = largo, 20 bytes)
 *   byte 1    : número de dispositivo (0xFF = receptor / dispositivo BT
 *               directo; 0x01..0x06 = dispositivo emparejado en un receptor;
 *               los dispositivos BT directos responden con 0x00)
 *   byte 2    : índice de la feature
 *   byte 3    : (función << 4) | software_id
 *   byte 4..  : parámetros (respuesta) / parámetros de entrada
 *
 * Las notificaciones llevan software_id = 0; por eso el cliente usa
 * software_id en 0x8..0xF para poder distinguir respuestas de notificaciones.
 */

namespace Mousa.Hidpp {

// Helper: Vala no permite `arr += otro_array`; hay que redimensionar y copiar.
public void append_all(ref uint8[] dest, uint8[] src) {
	int old = dest.length;
	dest.resize(old + src.length);
	for (int i = 0; i < src.length; i++) {
		dest[old + i] = src[i];
	}
}

public interface HidppTransport : Object {
	public abstract bool write_frame(uint8[] frame);
	// Devuelve null si transcurre el tiempo de espera sin datos.
	public abstract uint8[]? read_frame(int timeout_ms);
	// Descarta todo lo que haya en el búfer de entrada (implementación real).
	public abstract void drain();
	public abstract string describe { owned get; }
	// true cuando el nodo ha desaparecido: no volverá a dar tramas.
	public abstract bool closed { get; }
}

public class HidrawTransport : Object, HidppTransport {
	public string path { get; private set; }
	private int fd = -1;
	private bool _closed = false;
	public bool closed { get { return this._closed; } }

	public HidrawTransport(string path) throws Error {
		this.path = path;
		this.fd = Posix.open(path, Posix.O_RDWR | Posix.O_NONBLOCK);
		if (this.fd < 0) {
			throw new FileError.FAILED(
				"No se pudo abrir %s (errno %d). Necesitas permiso sobre el hidraw: instala packaging/99-mousa.rules (sudo), añade tu usuario al grupo «input» y re-inicia sesión."
					.printf(path, Posix.errno));
		}
	}

	~HidrawTransport() {
		if (this.fd >= 0) {
			Posix.close(this.fd);
			this.fd = -1;
		}
	}

	public string describe {
		owned get {
			return "hidraw:" + this.path;
		}
	}

	public bool write_frame(uint8[] frame) {
		long written = Posix.write(this.fd, frame, (size_t) frame.length);
		if (written < 0 && Posix.errno == Posix.ENODEV) {
			this._closed = true;
		}
		return written == (long) frame.length;
	}

	public uint8[]? read_frame(int timeout_ms) {
		Posix.pollfd[] fds = new Posix.pollfd[1];
		fds[0].fd = this.fd;
		fds[0].events = Posix.POLLIN;
		int ready = Posix.poll(fds, timeout_ms);
		if (ready <= 0) {
			return null;
		}
		if ((fds[0].revents & (Posix.POLLHUP | Posix.POLLERR | Posix.POLLNVAL)) != 0) {
			this._closed = true;
			return null;
		}
		uint8[] buf = new uint8[64];
		long n = Posix.read(this.fd, buf, (size_t) 64);
		if (n <= 0) {
			if (n == 0 || (Posix.errno != Posix.EAGAIN && Posix.errno != Posix.EINTR)) {
				this._closed = true;
			}
			return null;
		}
		buf.resize((int) n);
		return buf;
	}

	public void drain() {
		while (this.read_frame(0) != null) {
		}
	}
}

}
