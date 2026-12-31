/*
 * Descubrimiento de nodos HID de Logitech leyendo /sys (sin privilegios).
 *
 * Los dispositivos emparejados en un receptor Bolt/Unifying no aparecen como
 * nodos hidraw propios: se alcanzan enviando tramas HID++ al hidraw del
 * receptor con su número de dispositivo (0x01..0x06).
 */

namespace LogiLinux.Devices {

public class HidNode : Object {
	public string path;        // /dev/hidrawN
	public string hid_name;    // HID_NAME de sysfs
	public uint16 vid;
	public uint16 pid;
	public string uniq;        // dirección BT o vacío
	public string transport;   // "USB" / "Bluetooth"
	public string bus_id;      // p. ej. 0003:046D:C548.0001

	public bool is_receiver() {
		return this.vid == 0x046D && (this.pid == 0xC548 || this.pid == 0xC52B || this.pid == 0xC533);
	}

	public string display_name() {
		if (this.vid == 0x046D) {
			switch (this.pid) {
			case 0xC548: return "Logi Bolt Receiver";
			case 0xC52B: return "Unifying Receiver";
			case 0xC533: return "Logitech Receiver";
			case 0xB35B: return "MX Keys";
			case 0xB034: return "MX Master 3S";
			case 0xB023: return "MX Master 3";
			case 0xB35C: return "MX Keys Mini";
			}
		}
		if (this.hid_name != "") {
			return this.hid_name;
		}
		return "HID %04x:%04x".printf(this.vid, this.pid);
	}

	public string subtitle() {
		return "%s · %s · %04x:%04x".printf(this.path, this.transport, this.vid, this.pid);
	}
}

}
