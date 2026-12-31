namespace Mousa.Hidpp {

public class Hidpp20Client : Object {
	public HidppTransport transport { get; private set; }
	public uint8 devnumber { get; private set; }
	public string last_error { get; private set; }
	public int last_error_code { get; private set; }
	public int notifications_seen { get; private set; }
	// Los dispositivos Bluetooth directos solo aceptan tramas largas (0x11);
	// la corta (0x10) se escribe sin error pero el firmware la ignora.
	public bool force_long { get; set; default = false; }

	private uint8 next_sw = 8;

	public Hidpp20Client(HidppTransport transport, uint8 devnumber) {
		this.transport = transport;
		this.devnumber = devnumber;
		this.last_error = "";
		this.last_error_code = -1;
	}

	private uint8 alloc_sw() {
		uint8 sw = this.next_sw;
		this.next_sw = this.next_sw >= 15 ? 8 : this.next_sw + 1;
		return sw;
	}

	// Envía payload (feature byte + byte función/sw + parámetros) y espera
	// una respuesta cuyos dos primeros bytes sean exp0/exp1. Si mark >= 0,
	// el quinto byte de la respuesta debe coincidir con mark (ping).
	private uint8[]? transceive(uint8[] payload, uint8 exp0, uint8 exp1, int mark, int timeout_ms) {
		this.last_error_code = -1;
		this.transport.drain();

		bool is_long = this.force_long || payload.length > 5;
		uint8[] frame = {};
		frame += (uint8) (is_long ? 0x11 : 0x10);
		frame += this.devnumber;
		append_all(ref frame, payload);
		int target = is_long ? 20 : 7;
		while (frame.length < target) {
			frame += 0;
		}

		if (!this.transport.write_frame(frame)) {
			this.last_error = "fallo al escribir en " + this.transport.describe;
			return null;
		}

		int64 deadline = GLib.get_monotonic_time() + (int64) timeout_ms * 1000;
		while (true) {
			int64 remain_us = deadline - GLib.get_monotonic_time();
			if (remain_us <= 0) {
				this.last_error = "timeout esperando respuesta (dev 0x%02X)".printf(this.devnumber);
				return null;
			}
			uint8[]? f = this.transport.read_frame((int) (remain_us / 1000));
			if (f == null) {
				continue;
			}
			if (f.length < 3) {
				continue;
			}
			if (f[0] != 0x10 && f[0] != 0x11) {
				continue; // DJ (0x20) u otros reportes: no son HID++
			}
			if (f[1] != this.devnumber && f[1] != (this.devnumber ^ 0xFF)) {
				continue; // otro dispositivo del mismo receptor
			}
			uint8[] p = f[2:f.length];

			// Trama de error HID++ 2.0: [0xFF, feat, func|sw, código, ...]
			if (p.length >= 4 && p[0] == 0xFF && p[1] == exp0 && p[2] == exp1) {
				this.last_error_code = p[3];
				this.last_error = "error HID++ 0x%02X en la petición".printf(p[3]);
				return null;
			}
			// Trama de error HID++ 1.0: [0x8F, feat, func|sw, código, ...]
			if (p.length >= 4 && p[0] == 0x8F && p[1] == exp0 && p[2] == exp1) {
				this.last_error_code = p[3];
				this.last_error = "error HID++ 1.0 0x%02X en la petición".printf(p[3]);
				return null;
			}
			if (p.length >= 2 && p[0] == exp0 && p[1] == exp1) {
				if (mark >= 0 && (p.length <= 4 || p[4] != (uint8) mark)) {
					continue; // respuesta antigua: no es la nuestra
				}
				return p;
			}
			this.notifications_seen++;
		}
	}

	private uint8[]? request(uint8 feat_idx, uint8 func, uint8[] params, int timeout_ms = 2000) {
		uint8 sw = this.alloc_sw();
		uint8[] payload = { feat_idx, (uint8) ((func << 4) | sw) };
		append_all(ref payload, params);
		uint8[]? reply = this.transceive(payload, feat_idx, payload[1], -1, timeout_ms);
		if (reply == null) {
			return null;
		}
		return reply[2:reply.length];
	}

	// ROOT, función de ping. Devuelve "4.5" en un MX Master 3S / MX Keys.
	public string? ping(int timeout_ms = 500) {
		uint8 sw = this.alloc_sw();
		uint8 mark = 0x5A;
		uint8[] payload = { 0x00, (uint8) (0x10 | sw), 0x00, 0x00, mark };
		uint8[]? reply = this.transceive(payload, 0x00, payload[1], mark, timeout_ms);
		if (reply == null || reply.length < 4) {
			return null;
		}
		return "%d.%d".printf(reply[2], reply[3]);
	}

	// ROOT.GetFeature(feature_id): devuelve el índice asignado o -1.
	public int get_feature(uint16 feature_id, out uint8 version, out uint8 flags) {
		version = 0;
		flags = 0;
		uint8[]? reply = this.request(0x00, 0x00, {
			(uint8) ((feature_id >> 8) & 0xFF),
			(uint8) (feature_id & 0xFF)
		});
		if (reply == null || reply.length < 3 || reply[0] == 0) {
			return -1;
		}
		flags = reply[1];
		version = reply[2];
		return reply[0];
	}

	public int feature_index(uint16 feature_id) {
		uint8 version, flags;
		return this.get_feature(feature_id, out version, out flags);
	}

	// Enumera todas las features mediante FEATURE_SET (0x0001):
	// GetCount (función 0) y GetFeatureInfo (función 1, parámetro = índice).
	public FeatureEntry[] enumerate_features() {
		FeatureEntry[] entries = {};
		int fs = this.feature_index(0x0001);
		if (fs < 0) {
			this.last_error = "el dispositivo no expone FEATURE_SET: " + this.last_error;
			return entries;
		}
		uint8[]? count_reply = this.request((uint8) fs, 0x00, {});
		if (count_reply == null || count_reply.length < 1) {
			this.last_error = "FEATURE_SET.GetCount falló: " + this.last_error;
			return entries;
		}
		int total = count_reply[0] + 1; // GetCount excluye ROOT del conteo
		for (int i = 0; i < total; i++) {
			uint8[]? info = this.request((uint8) fs, 0x01, { (uint8) i });
			if (info == null || info.length < 4) {
				continue;
			}
			FeatureEntry e = new FeatureEntry();
			e.index = (uint8) i;
			e.id = (uint16) ((info[0] << 8) | (uint16) info[1]);
			e.type_byte = info[2];
			e.version = info[3];
			e.name = feature_name(e.id);
			entries += e;
		}
		return entries;
	}

	public static string feature_name(uint16 id) {
		switch (id) {
		case 0x0000: return "ROOT";
		case 0x0001: return "FEATURE_SET";
		case 0x0003: return "DEVICE_FW_VERSION";
		case 0x0005: return "DEVICE_NAME";
		case 0x0007: return "DEVICE_FRIENDLY_NAME";
		case 0x0020: return "RESET";
		case 0x1000: return "BATTERY_STATUS";
		case 0x1004: return "UNIFIED_BATTERY";
		case 0x1814: return "CHANGE_HOST";
		case 0x1815: return "HOSTS_INFO";
		case 0x1982: return "BACKLIGHT2";
		case 0x1B00: return "REPROG_CONTROLS";
		case 0x1B01: return "REPROG_CONTROLS_V2";
		case 0x1B02: return "REPROG_CONTROLS_V2_2";
		case 0x1B03: return "REPROG_CONTROLS_V3";
		case 0x1B04: return "REPROG_CONTROLS_V4";
		case 0x2110: return "SMARTSHIFT";
		case 0x2120: return "HI_RES_SCROLLING";
		case 0x2121: return "HIRES_WHEEL";
		case 0x2150: return "THUMB_WHEEL";
		case 0x2201: return "ADJUSTABLE_DPI";
		case 0x2202: return "EXTENDED_ADJUSTABLE_DPI";
		case 0x40A3: return "K375S_FN_INVERSION";
		case 0x4521: return "KEYBOARD_DISABLE_KEYS";
		case 0x4531: return "MULTIPLATFORM";
		case 0x6501: return "GESTURE_2";
		default: return "unknown:%04X".printf(id);
		}
	}

	// --- REPROG_CONTROLS_V4 (0x1B04) ---

	public int reprog4_index() {
		return this.feature_index(0x1B04);
	}

	// Función 0: número de controles.
	public int control_count(int feat_idx) {
		uint8[]? reply = this.request((uint8) feat_idx, 0x00, {});
		if (reply == null || reply.length < 1) {
			return -1;
		}
		return reply[0];
	}

	// Función 1: datos de un control por índice (!HHBBBBB).
	public ControlInfo? get_control(int feat_idx, int index) {
		uint8[]? r = this.request((uint8) feat_idx, 0x01, { (uint8) index });
		if (r == null || r.length < 9) {
			return null;
		}
		var control = new ControlInfo();
		control.index = (uint8) index;
		control.cid = (uint16) ((r[0] << 8) | r[1]);
		control.task_id = (uint16) ((r[2] << 8) | r[3]);
		control.flags = (uint16) (r[4] | (r[8] << 8));
		control.pos = r[5];
		control.group = r[6];
		control.group_mask = r[7];
		control.mapping_flags = 0;
		control.mapped_to = control.cid;
		return control;
	}

	// Función 2 (GetCidReporting): flags actuales y destino del remapeo.
	// mapped_to == cid significa «sin remapear».
	public int get_cid_reporting(int feat_idx, uint16 cid, out uint16 mapped_to) {
		mapped_to = cid;
		uint8[]? r = this.request((uint8) feat_idx, 0x02, {
			(uint8) ((cid >> 8) & 0xFF),
			(uint8) (cid & 0xFF)
		});
		if (r == null || r.length < 5) {
			return -1;
		}
		// Respuesta: cid(2), flags1(1), mapped_to(2), flags2(1) si long.
		mapped_to = (uint16) ((r[3] << 8) | r[4]);
		if (mapped_to == 0) {
			mapped_to = cid;
		}
		int flags = r[2];
		if (r.length > 5) {
			flags |= (r[5] << 8);
		}
		return flags;
	}

	// Función 3 (SetCidReporting): paquete cid + byte de flags + remap u16.
	// Cada bit de flag va acompañado de su bit «Xvalid» (bit << 1), que es
	// el que indica al dispositivo que ese flag debe aplicarse.
	private bool set_mapping_flag(int feat_idx, uint16 cid, uint16 flag, bool active) {
		uint8 bfield = (uint8) (flag << 1);
		if (active) {
			bfield |= (uint8) flag;
		}
		uint8[]? r = this.request((uint8) feat_idx, 0x03, {
			(uint8) ((cid >> 8) & 0xFF),
			(uint8) (cid & 0xFF),
			bfield,
			0, 0
		});
		return r != null && r.length >= 3 && r[2] == bfield;
	}

	public bool set_diverted(int feat_idx, uint16 cid, bool diverted) {
		return this.set_mapping_flag(feat_idx, cid, ControlInfo.MAPPING_DIVERTED, diverted);
	}

	public bool set_persistently_diverted(int feat_idx, uint16 cid, bool diverted) {
		return this.set_mapping_flag(feat_idx, cid, ControlInfo.MAPPING_PERSISTENTLY_DIVERTED, diverted);
	}

	public bool set_raw_xy(int feat_idx, uint16 cid, bool raw_xy) {
		return this.set_mapping_flag(feat_idx, cid, ControlInfo.MAPPING_RAW_XY, raw_xy);
	}

	// Lee la siguiente trama HID++ (respuesta o notificación) sin esperar
	// una respuesta concreta. Devuelve el payload (sin report id ni dev).
	public uint8[]? read_notification(int timeout_ms, out uint8 devnumber_out) {
		devnumber_out = 0;
		uint8[]? f = this.transport.read_frame(timeout_ms);
		if (f == null || f.length < 3) {
			return null;
		}
		if (f[0] != 0x10 && f[0] != 0x11) {
			return null;
		}
		devnumber_out = f[1];
		return f[2:f.length];
	}

	// Lee el siguiente evento de control divertido de la feature indicada.
	// payload: [feat_idx, func|sw0, datos...]; sw debe ser 0 (notificación).
	public ControlEvent? read_event(int feat_idx, int timeout_ms) {
		uint8 devn;
		uint8[]? p = this.read_notification(timeout_ms, out devn);
		if (p == null || p.length < 4) {
			return null;
		}
		if (p[0] != (uint8) feat_idx || (p[1] & 0x0F) != 0) {
			return null;
		}
		var ev = new ControlEvent();
		uint8 func = p[1] >> 4;
		if (func == 0) {
			// Lista de u16 BE con los cids actualmente pulsados; 0 = fin.
			ev.kind = ControlEventKind.STATE_CHANGED;
			uint16[] pressed = {};
			for (int i = 2; i + 1 < p.length; i += 2) {
				uint16 cid = (uint16) ((p[i] << 8) | p[i + 1]);
				if (cid == 0) {
					break;
				}
				pressed += cid;
			}
			ev.pressed_cids = pressed;
		} else if (func == 1 && p.length >= 6) {
			ev.kind = ControlEventKind.RAW_XY;
			ev.dx = signed16(p[2], p[3]);
			ev.dy = signed16(p[4], p[5]);
		} else {
			return null;
		}
		return ev;
	}

	private static int16 signed16(uint8 hi, uint8 lo) {
		int v = (hi << 8) | lo;
		return (int16) (v >= 32768 ? v - 65536 : v);
	}

	// --- Ajustes de teclado ---

	// BACKLIGHT2 (0x1982) función 0: leer estado completo (LE).
	public BacklightInfo? get_backlight() {
		int feat_idx = this.feature_index(0x1982);
		if (feat_idx < 0) {
			return null;
		}
		uint8[]? r = this.request((uint8) feat_idx, 0x00, {});
		if (r == null || r.length < 12) {
			return null;
		}
		var info = new BacklightInfo();
		info.enabled = r[0] != 0;
		info.options = r[1];
		info.supported = r[2];
		info.effects = (uint16) (r[3] | (r[4] << 8));
		info.level = r[5];
		info.duration_hands_out = (uint16) (r[6] | (r[7] << 8));
		info.duration_hands_in = (uint16) (r[8] | (r[9] << 8));
		info.duration_powered = (uint16) (r[10] | (r[11] << 8));
		return info;
	}

	// BACKLIGHT2 función 1: escribir conservando el resto de campos.
	public bool set_backlight(bool enabled, int mode) {
		BacklightInfo? info = this.get_backlight();
		if (info == null) {
			return false;
		}
		int feat_idx = this.feature_index(0x1982);
		uint8 options = (uint8) ((info.options & 0x07) | (mode << 3));
		uint8 level = mode == 3 ? info.level : 0;
		uint8[] params = {
			enabled ? 1 : 0, options, 0xFF, level,
			(uint8) info.duration_hands_out, (uint8) (info.duration_hands_out >> 8),
			(uint8) info.duration_hands_in, (uint8) (info.duration_hands_in >> 8),
			(uint8) info.duration_powered, (uint8) (info.duration_powered >> 8)
		};
		return this.request((uint8) feat_idx, 0x01, params) != null;
	}

	public bool set_backlight_level(uint8 level) {
		BacklightInfo? info = this.get_backlight();
		if (info == null) {
			return false;
		}
		int feat_idx = this.feature_index(0x1982);
		int mode = info.mode();
		uint8[] params = {
			info.enabled ? 1 : 0, info.options, 0xFF, level,
			(uint8) info.duration_hands_out, (uint8) (info.duration_hands_out >> 8),
			(uint8) info.duration_hands_in, (uint8) (info.duration_hands_in >> 8),
			(uint8) info.duration_powered, (uint8) (info.duration_powered >> 8)
		};
		if (mode != 3) {
			// El nivel solo se aplica en modo manual; se conserva el modo.
			params[3] = 0;
		}
		return this.request((uint8) feat_idx, 0x01, params) != null;
	}

	// Byte del host actual según HOSTS_INFO (0x1815) función 0, offset 3.
	private int current_host() {
		int feat_idx = this.feature_index(0x1815);
		if (feat_idx < 0) {
			return 0xFF;
		}
		uint8[]? r = this.request((uint8) feat_idx, 0x00, {});
		if (r == null || r.length < 4) {
			return 0xFF;
		}
		return r[3];
	}

	// K375S_FN_INVERSION (0x40A3): leer [host] -> valor en el byte 1.
	// Devuelve -1 si no disponible.
	public int get_fn_swap() {
		int feat_idx = this.feature_index(0x40A3);
		if (feat_idx >= 0) {
			uint8[]? r = this.request((uint8) feat_idx, 0x00, { (uint8) this.current_host() });
			if (r != null && r.length >= 2) {
				return r[1];
			}
		}
		// FN_INVERSION genérica (0x40A0): mismo formato sin prefijo.
		feat_idx = this.feature_index(0x40A0);
		if (feat_idx < 0) {
			return -1;
		}
		uint8[]? r = this.request((uint8) feat_idx, 0x00, {});
		if (r == null || r.length < 1) {
			return -1;
		}
		return r[0];
	}

	public bool set_fn_swap(bool swap) {
		int feat_idx = this.feature_index(0x40A3);
		if (feat_idx >= 0) {
			uint8[]? r = this.request((uint8) feat_idx, 0x01, {
				(uint8) this.current_host(), swap ? 1 : 0
			});
			return r != null && r.length >= 2 && r[1] == (swap ? 1 : 0);
		}
		feat_idx = this.feature_index(0x40A0);
		if (feat_idx < 0) {
			return false;
		}
		return this.request((uint8) feat_idx, 0x01, { swap ? 1 : 0 }) != null;
	}

	// KEYBOARD_DISABLE_KEYS (0x4521): soportadas func.0, leer func.1, escribir func.2.
	public int get_disable_supported() {
		int feat_idx = this.feature_index(0x4521);
		if (feat_idx < 0) {
			return -1;
		}
		uint8[]? r = this.request((uint8) feat_idx, 0x00, {});
		return (r != null && r.length >= 1) ? r[0] : -1;
	}

	public int get_disable_mask() {
		int feat_idx = this.feature_index(0x4521);
		if (feat_idx < 0) {
			return -1;
		}
		uint8[]? r = this.request((uint8) feat_idx, 0x01, {});
		return (r != null && r.length >= 1) ? r[0] : -1;
	}

	public bool set_disable_mask(int mask) {
		int feat_idx = this.feature_index(0x4521);
		if (feat_idx < 0) {
			return false;
		}
		return this.request((uint8) feat_idx, 0x02, { (uint8) mask }) != null;
	}

	// MULTIPLATFORM (0x4531): soportadas func.0, descriptor func.1,
	// leer func.0 (plataforma en el byte 6), escribir func.3 [0xFF, plataforma].
	public OsDescriptor[] get_os_descriptors() {
		OsDescriptor[] descriptors = {};
		int feat_idx = this.feature_index(0x4531);
		if (feat_idx < 0) {
			return descriptors;
		}
		uint8[]? r = this.request((uint8) feat_idx, 0x00, {});
		if (r == null || r.length < 3) {
			return descriptors;
		}
		int count = r[2];
		for (int i = 0; i < count; i++) {
			uint8[]? d = this.request((uint8) feat_idx, 0x01, { (uint8) i });
			if (d == null || d.length < 8) {
				continue;
			}
			var desc = new OsDescriptor();
			desc.platform = d[0];
			desc.os_flags = (uint16) ((d[2] << 8) | d[3]);
			desc.low = (uint16) ((d[4] << 8) | d[5]);
			desc.high = (uint16) ((d[6] << 8) | d[7]);
			descriptors += desc;
		}
		return descriptors;
	}

	public int get_platform() {
		int feat_idx = this.feature_index(0x4531);
		if (feat_idx < 0) {
			return -1;
		}
		uint8[]? r = this.request((uint8) feat_idx, 0x00, {});
		if (r == null || r.length <= 6) {
			return -1;
		}
		return r[6];
	}

	public bool set_platform(int platform) {
		int feat_idx = this.feature_index(0x4531);
		if (feat_idx < 0) {
			return false;
		}
		return this.request((uint8) feat_idx, 0x03, { 0xFF, (uint8) platform }) != null;
	}

	// DEVICE_NAME (0x0005) función 0: [tipo, nombre...]. Devuelve null si falla.
	public string? device_name() {
		int feat_idx = this.feature_index(0x0005);
		if (feat_idx < 0) {
			return null;
		}
		uint8[]? r = this.request((uint8) feat_idx, 0x00, {});
		if (r == null || r.length < 2) {
			return null;
		}
		string name = "";
		for (int i = 1; i < r.length && r[i] != 0; i++) {
			name += (string) ((char) r[i]);
		}
		name = name.strip();
		return name.length > 0 ? name : null;
	}

	// Nivel de batería 0-100, o -1 si no disponible.
	// UNIFIED_BATTERY (0x1004) función 1: [descarga %, nivel enum, estado, ...].
	// BATTERY_STATUS (0x1000) función 0: [descarga %, siguiente nivel, estado].
	public int battery_level() {
		int feat_idx = this.feature_index(0x1004);
		if (feat_idx >= 0) {
			uint8[]? r = this.request((uint8) feat_idx, 0x01, {});
			if (r != null && r.length >= 2) {
				if (r[0] <= 100 && r[0] > 0) {
					return r[0];
				}
				// Sin porcentaje fino: aproximar desde el enum de nivel.
				switch (r[1]) {
				case 8: return 90;
				case 4: return 50;
				case 2: return 20;
				case 1: return 5;
				default: return 0;
				}
			}
		}
		feat_idx = this.feature_index(0x1000);
		if (feat_idx < 0) {
			return -1;
		}
		uint8[]? r = this.request((uint8) feat_idx, 0x00, {});
		if (r == null || r.length < 1 || r[0] > 100) {
			return -1;
		}
		return r[0];
	}

	public bool set_os_by_name(string os_name) {
		string want = os_name.strip().ascii_up();
		foreach (OsDescriptor desc in this.get_os_descriptors()) {
			if (desc.os_name().ascii_up() == want) {
				return this.set_platform(desc.platform);
			}
		}
		return false;
	}
}
}
