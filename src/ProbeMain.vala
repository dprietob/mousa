/*
 * mousa-probe: lista nodos HID de Logitech y sondea HID++ 2.0.
 *
 *   mousa-probe --list             (defecto) enumera vía sysfs, sin privilegios
 *   mousa-probe --probe [/dev/hidrawN]
 *                                  ping + enumeración de features por HID++
 *                                  (necesita permiso sobre hidraw: ver udev)
 *   mousa-probe --self-test         prueba el cliente con un transporte simulado
 */
using Mousa.Hidpp;
using Mousa.Devices;
using Mousa.Remapping;
using Mousa.Input;

private bool opt_controls = false;
private bool opt_settings = false;

private int parse_hex_value(string s_in) {
	string s = s_in;
	if (s.has_prefix("0x") || s.has_prefix("0X")) {
		s = s.substring(2);
	}
	int value = 0;
	for (int i = 0; i < s.length; i++) {
		unichar c = s[i];
		int digit;
		if (c >= '0' && c <= '9') {
			digit = (int) c - '0';
		} else if (c >= 'a' && c <= 'f') {
			digit = (int) c - 'a' + 10;
		} else if (c >= 'A' && c <= 'F') {
			digit = (int) c - 'A' + 10;
		} else {
			break;
		}
		value = value * 16 + digit;
	}
	return value;
}

// Transporte en memoria para pruebas: reproduce la secuencia de respuestas
// que daría un dispositivo BT directo (número 0xFF, respuesta con 0x00).
public class FakeTransport : Object, HidppTransport {
	public bool closed { get { return false; } }
	// Cola propia: Vala no admite arrays dentro de contenedores genéricos ni
	// arrays apilados; guardamos cada trama como cadena hexadecimal.
	private string[] responses = {};
	private int resp_index = 0;
	public uint8[] last_frame = {};
	public int writes = 0;

	public string describe {
		owned get {
			return "fake";
		}
	}

	public bool write_frame(uint8[] frame) {
		this.writes++;
		this.last_frame = frame;
		return true;
	}

	private static string to_hex(uint8[] data) {
		var sb = new StringBuilder();
		foreach (uint8 b in data) {
			sb.append_printf("%02x", b);
		}
		return sb.str;
	}

	private static uint8[] from_hex(string hex) {
		uint8[] data = {};
		for (int i = 0; i + 1 < hex.length; i += 2) {
			int hi = hex[i] >= 'a' ? hex[i] - 'a' + 10 : hex[i] - '0';
			int lo = hex[i + 1] >= 'a' ? hex[i + 1] - 'a' + 10 : hex[i + 1] - '0';
			data += (uint8) (hi * 16 + lo);
		}
		return data;
	}

	public uint8[]? read_frame(int timeout_ms) {
		if (this.resp_index >= this.responses.length) {
			return null;
		}
		return from_hex(this.responses[this.resp_index++]);
	}

	public void drain() {
		// No-op: en las pruebas las respuestas solo deben llegar tras escribir.
	}

	public void enqueue(uint8[] frame) {
		this.responses += to_hex(frame);
	}
}

private uint8[] make_frame(uint8 report, uint8 dev, uint8[] payload) {
	uint8[] frame = { report, dev };
	append_all(ref frame, payload);
	int target = report == 0x11 ? 20 : 7;
	while (frame.length < target) {
		frame += 0;
	}
	return frame;
}

private int run_self_test() {
	FakeTransport fake = new FakeTransport();
	Hidpp20Client client = new Hidpp20Client(fake, 0xFF);

	// Los software_id se asignan en orden: 8, 9, 10, ...
	// 1) Ping: petición [00, 18, 00, 00, 5A], respuesta protocolo 4.5.
	fake.enqueue(make_frame(0x10, 0x00, { 0x00, 0x18, 4, 5, 0x5A }));
	string? proto = client.ping();
	if (proto != "4.5") {
		stderr.printf("SELF-TEST FALLO: ping = %s (%s)\n", proto ?? "null", client.last_error);
		return 1;
	}
	// 2) ROOT.GetFeature(FEATURE_SET=0x0001) -> índice 1.
	fake.enqueue(make_frame(0x10, 0x00, { 0x00, 0x09, 1, 0, 0 }));
	// 3) FEATURE_SET.GetCount -> 2 (+ROOT = 3 features en total).
	fake.enqueue(make_frame(0x10, 0x00, { 1, 0x0A, 2, 0, 0 }));
	// 4) GetFeatureInfo(0) -> ROOT 0x0000 v0 (trama larga: la respuesta no cabe en 7 bytes)
	fake.enqueue(make_frame(0x11, 0x00, { 1, 0x1B, 0x00, 0x00, 0, 0 }));
	// 5) GetFeatureInfo(1) -> FEATURE_SET 0x0001 v0
	fake.enqueue(make_frame(0x11, 0x00, { 1, 0x1C, 0x00, 0x01, 0, 0 }));
	// 6) GetFeatureInfo(2) -> REPROG_CONTROLS_V4 0x1B04 v5
	fake.enqueue(make_frame(0x11, 0x00, { 1, 0x1D, 0x1B, 0x04, 0, 5 }));

	FeatureEntry[] entries = client.enumerate_features();
	if (entries.length != 3) {
		stderr.printf("SELF-TEST FALLO: %d features (%s)\n", entries.length, client.last_error);
		return 1;
	}
	if (entries[2].id != 0x1B04 || entries[2].version != 5 || entries[2].name != "REPROG_CONTROLS_V4") {
		stderr.printf("SELF-TEST FALLO: feature[2] = %s\n", entries[2].to_string());
		return 1;
	}
	stdout.printf("SELF-TEST OK: ping=%s, %d features, última petición de %d bytes\n",
		proto, entries.length, fake.last_frame.length);
	return 0;
}

private HidNode? find_node(Array<HidNode> nodes, string path) {
	for (int i = 0; i < (int) nodes.length; i++) {
		if (nodes.index(i).path == path) {
			return nodes.index(i);
		}
	}
	return null;
}

private void print_device(Hidpp20Client client, uint8 dev, string proto) {
	stdout.printf("  dispositivo 0x%02X: HID++ %s\n", dev, proto);
	FeatureEntry[] features = client.enumerate_features();
	if (features.length == 0) {
		stdout.printf("    (sin enumeración de features: %s)\n", client.last_error);
		return;
	}
	foreach (FeatureEntry f in features) {
		stdout.printf("    %s\n", f.to_string());
	}
	if (opt_controls) {
		var action = new ListControlsAction(client);
		foreach (ControlInfo c in action.execute()) {
			stdout.printf("    control: %s\n", c.to_string());
		}
	}
	if (opt_settings) {
		BacklightInfo? bl = client.get_backlight();
		if (bl != null) {
			stdout.printf("    %s\n", bl.to_string());
		}
		int fn_swap = client.get_fn_swap();
		if (fn_swap >= 0) {
			stdout.printf("    fn_swap=%d\n", fn_swap);
		}
		int disable_supported = client.get_disable_supported();
		if (disable_supported >= 0) {
			stdout.printf("    disable_keys supported=0x%02X mask=0x%02X\n",
				disable_supported, client.get_disable_mask());
		}
		int platform = client.get_platform();
		if (platform >= 0) {
			foreach (OsDescriptor desc in client.get_os_descriptors()) {
				string current = desc.platform == platform ? " (actual)" : "";
				stdout.printf("    os: %s%s\n", desc.to_string(), current);
			}
		}
	}
}

private int probe_node(HidNode? node, string path) {
	if (node == null) {
		stderr.printf("%s: nodo no encontrado en sysfs\n", path);
		return 2;
	}
	DeviceSession[] sessions;
	try {
		sessions = DeviceConnector.connect_node(node);
	} catch (Error e) {
		stderr.printf("%s: %s\n", path, e.message);
		return 2;
	}
	if (sessions.length == 0) {
		stdout.printf("%s (%s): sin respuesta HID++\n", path, node.display_name());
		return 1;
	}
	foreach (DeviceSession session in sessions) {
		print_device(session.client, session.devnumber, session.protocol);
		session.close();
	}
	return 0;
}

// Escucha tramas crudas del hidraw durante unos segundos (útil para ver
// notificaciones al pulsar teclas/botones). Uso: --listen /dev/hidrawN [segs]
private int listen_node(string path, int seconds) {
	HidrawTransport transport;
	try {
		transport = new HidrawTransport(path);
	} catch (Error e) {
		stderr.printf("%s: %s\n", path, e.message);
		return 2;
	}
	stdout.printf("Escuchando %s durante %ds (Ctrl+C para terminar)...\n", path, seconds);
	int64 deadline = GLib.get_monotonic_time() + (int64) seconds * 1000000;
	int count = 0;
	while (GLib.get_monotonic_time() < deadline) {
		uint8[]? frame = transport.read_frame(250);
		if (frame == null) {
			continue;
		}
		count++;
		var sb = new StringBuilder();
		foreach (uint8 b in frame) {
			sb.append_printf("%02x ", b);
		}
		stdout.printf("[%d] %s\n", frame.length, sb.str);
	}
	stdout.printf("Total: %d tramas\n", count);
	return 0;
}

// Desvía un control y escucha sus notificaciones HID++ durante unos segundos
// (pensado para pulsar físicamente el botón mientras corre). Restaura el
// estado al terminar. Uso: --divert-listen /dev/hidrawN 0x02 0x53 20 [rawxy]
private int divert_listen_node(Array<HidNode> nodes, string path, uint8 devnum, uint16 cid, int seconds, bool raw_xy) {
	HidrawTransport transport;
	try {
		transport = new HidrawTransport(path);
	} catch (Error e) {
		stderr.printf("%s: %s\n", path, e.message);
		return 2;
	}
	HidNode? node = find_node(nodes, path);
	var client = new Hidpp20Client(transport, devnum);
	bool direct = node == null || !node.is_receiver();
	if (direct) {
		client.force_long = true;
	}
	string? proto = client.ping(direct ? 4000 : 2000);
	if (proto == null) {
		stderr.printf("sin respuesta HID++ en dev 0x%02X (%s)\n", devnum, client.last_error);
		return 1;
	}
	int feat_idx = client.reprog4_index();
	if (feat_idx < 0) {
		stderr.printf("el dispositivo no expone REPROG_CONTROLS_V4\n");
		return 1;
	}
	uint16 mapped;
	int before = client.get_cid_reporting(feat_idx, cid, out mapped);
	var action = new SetDiversionAction(client);
	bool ok = action.execute(cid, true);
	if (raw_xy) {
		ok = action.execute_raw_xy(cid, true) && ok;
	}
	stdout.printf("cid 0x%04X divertido=%s rawxy=%s (mapping antes=%d, ahora=%d)\n",
		cid, ok.to_string(), raw_xy.to_string(), before,
		client.get_cid_reporting(feat_idx, cid, out mapped));
	stdout.printf("Escuchando notificaciones %ds: pulsa el control ahora...\n", seconds);
	int64 deadline = GLib.get_monotonic_time() + (int64) seconds * 1000000;
	int count = 0;
	while (GLib.get_monotonic_time() < deadline) {
		// Crudo: cualquier report id, para no perder el evento si llega
		// por otra ruta (DJ, etc.). Las HID++ divertidas serán 0x10/0x11.
		uint8[]? frame = transport.read_frame(250);
		if (frame == null) {
			continue;
		}
		count++;
		var sb = new StringBuilder();
		foreach (uint8 b in frame) {
			sb.append_printf("%02x ", b);
		}
		stdout.printf("[%d] %s\n", frame.length, sb.str);
	}
	action.execute(cid, false);
	if (raw_xy) {
		action.execute_raw_xy(cid, false);
	}
	stdout.printf("Restaurado (mapping=%d). Notificaciones: %d\n",
		client.get_cid_reporting(feat_idx, cid, out mapped), count);
	return 0;
}

// Crea un dispositivo virtual uinput temporal y comprueba que aparece en
// /proc/bus/input/devices. No emite ninguna tecla.
private int run_uinput_test() {
	var injector = new UinputInjector();
	try {
		injector.create("Mousa Probe");
	} catch (Error e) {
		stderr.printf("uinput: %s\n", e.message);
		return 2;
	}
	string devices;
	try {
		FileUtils.get_contents("/proc/bus/input/devices", out devices, null);
	} catch (Error e) {
		stderr.printf("no se pudo leer /proc/bus/input/devices: %s\n", e.message);
		injector.destroy();
		return 1;
	}
	bool found = devices.contains("Mousa Probe");
	injector.destroy();
	if (!found) {
		stderr.printf("el dispositivo virtual no apareció en /proc/bus/input/devices\n");
		return 1;
	}
	stdout.printf("UINPUT TEST OK: dispositivo virtual creado y destruido\n");
	return 0;
}

// Demo extremo a extremo: desvía un control y reemite sus pulsaciones a
// través del dispositivo virtual uinput. Uso: --remap-demo /dev/hidrawN 0xDEV 0xCID segs
private int remap_demo_node(Array<HidNode> nodes, string path, uint8 devnum, uint16 cid, int seconds) {
	HidrawTransport transport;
	try {
		transport = new HidrawTransport(path);
	} catch (Error e) {
		stderr.printf("%s: %s\n", path, e.message);
		return 2;
	}
	HidNode? node = find_node(nodes, path);
	var client = new Hidpp20Client(transport, devnum);
	bool direct = node == null || !node.is_receiver();
	if (direct) {
		client.force_long = true;
	}
	if (client.ping(direct ? 4000 : 2000) == null) {
		stderr.printf("sin respuesta HID++ en dev 0x%02X (%s)\n", devnum, client.last_error);
		return 1;
	}
	var injector = new UinputInjector();
	try {
		injector.create("Mousa Remap");
	} catch (Error e) {
		stderr.printf("uinput: %s\n", e.message);
		return 2;
	}
	stdout.printf("Demo remapeo: cid 0x%04X -> BTN_SIDE virtual durante %ds. Pulsa el botón...\n", cid, seconds);
	var action = new RemapControlAction(client, injector);
	int presses = action.execute(cid, seconds);
	injector.destroy();
	stdout.printf("Demo terminada: %d pulsaciones traducidas vía uinput\n", presses);
	return presses > 0 ? 0 : 1;
}

int main(string[] args) {
	Array<HidNode> nodes = DeviceDiscovery.discover();

	if (args.length > 1 && args[1] == "--self-test") {
		return run_self_test();
	}

	if (args.length > 1 && args[1] == "--listen" && args.length > 2) {
		int secs = args.length > 3 ? int.parse(args[3]) : 10;
		return listen_node(args[2], secs);
	}

	if (args.length > 1 && args[1] == "--config-test" && args.length > 2) {
		try {
			var profile = RemapProfile.load_from_file(args[2]);
			stdout.printf("%s: %d mapeos válidos\n", args[2], profile.mappings.length);
			foreach (var mapping in profile.mappings) {
				stdout.printf("  %s\n", mapping.to_string());
			}
			return 0;
		} catch (Error e) {
			stderr.printf("%s: %s\n", args[2], e.message);
			return 2;
		}
	}

	if (args.length > 1 && args[1] == "--uinput-test") {
		return run_uinput_test();
	}

	if (args.length > 1 && args[1] == "--divert-listen" && args.length >= 6) {
		uint8 devnum = (uint8) parse_hex_value(args[3]);
		uint16 cid = (uint16) parse_hex_value(args[4]);
		int secs = int.parse(args[5]);
		bool raw_xy = args.length > 6 && args[6] == "rawxy";
		return divert_listen_node(nodes, args[2], devnum, cid, secs, raw_xy);
	}

	if (args.length > 1 && args[1] == "--remap-demo" && args.length >= 6) {
		uint8 devnum = (uint8) parse_hex_value(args[3]);
		uint16 cid = (uint16) parse_hex_value(args[4]);
		int secs = int.parse(args[5]);
		return remap_demo_node(nodes, args[2], devnum, cid, secs);
	}

	if (args.length > 1 && (args[1] == "--probe" || args[1] == "--controls" || args[1] == "--settings")) {
		opt_controls = args[1] == "--controls";
		opt_settings = args[1] == "--settings";
		int rc = 0;
		if (args.length > 2) {
			string path = args[2];
			rc = probe_node(find_node(nodes, path), path);
		} else {
			bool any_logitech = false;
			for (int i = 0; i < (int) nodes.length; i++) {
				HidNode n = nodes.index(i);
				if (n.vid == 0x046D) {
					any_logitech = true;
					int r = probe_node(n, n.path);
					if (rc == 0 && r != 0) {
						rc = r;
					}
				}
			}
			if (!any_logitech) {
				stderr.printf("No se encontró ningún nodo HID de Logitech (046d).\n");
				return 1;
			}
		}
		return rc;
	}

	// --list (defecto)
	stdout.printf("%-14s %-28s %-10s %s\n", "NODO", "NOMBRE", "TRANSPORTE", "ID");
	for (int i = 0; i < (int) nodes.length; i++) {
		HidNode n = nodes.index(i);
		string mark = n.vid == 0x046D ? "  <- Logitech" : "";
		stdout.printf("%-14s %-28s %-10s %04x:%04x%s\n",
			n.path, n.display_name(), n.transport, n.vid, n.pid, mark);
	}
	stdout.printf("\nSondea HID++ con: mousa-probe --probe [/dev/hidrawN]\n");
	return 0;
}
