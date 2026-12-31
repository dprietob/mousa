namespace LogiLinux.Devices {

public class DeviceDiscovery : Object
{

// int.parse() es decimal y se detiene en las letras hex: parseo manual.
private static int parse_hex(string s) {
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

private static string? sysfs_uevent_value(string uevent, string key) {
	foreach (string line in uevent.split("\n")) {
		string[] parts = line.split("=", 2);
		if (parts.length == 2 && parts[0] == key) {
			return parts[1];
		}
	}
	return null;
}

// Enumera /dev/hidraw* y resuelve cada nodo a su dispositivo HID en sysfs.
public static Array<HidNode> discover() {
	Array<HidNode> nodes = new Array<HidNode>();
	Dir? dir = null;
	try {
		dir = Dir.open("/sys/class/hidraw");
	} catch (Error e) {
		return nodes;
	}
	if (dir == null) {
		return nodes;
	}
	string? entry;
	while ((entry = dir.read_name()) != null) {
		if (!entry.has_prefix("hidraw")) {
			continue;
		}
		string link = "/sys/class/hidraw/" + entry + "/device";
		// GLib.File.read_link no está en el vapi de esta versión: readlink(2).
		char[] link_buf = new char[4096];
		long link_len = Posix.readlink(link, link_buf);
		if (link_len <= 0) {
			continue;
		}
		string target = ((string) link_buf).substring(0, (int) link_len);
		string devname = Path.get_basename(target);
		string uevent_path = "/sys/bus/hid/devices/" + devname + "/uevent";
		string uevent;
		try {
			FileUtils.get_contents(uevent_path, out uevent, null);
		} catch (Error e) {
			continue;
		}
		HidNode node = new HidNode();
		node.path = "/dev/" + entry;
		node.bus_id = devname;
		node.hid_name = sysfs_uevent_value(uevent, "HID_NAME") ?? "";
		node.uniq = sysfs_uevent_value(uevent, "HID_UNIQ") ?? "";
		string? hid_id = sysfs_uevent_value(uevent, "HID_ID");
		int bus = 0;
		if (hid_id != null) {
			string[] parts = hid_id.split(":");
			if (parts.length >= 3) {
				bus = parse_hex(parts[0]);
				node.vid = (uint16) parse_hex(parts[1]);
				string pid_str = parts[2].split(".")[0];
				node.pid = (uint16) parse_hex(pid_str);
			}
		}
		node.transport = bus == 5 ? "Bluetooth" : (bus == 3 ? "USB" : "bus %d".printf(bus));
		// Inserción ordenada por número de hidraw (el orden de Dir no se garantiza).
		int num = int.parse(entry.substring("hidraw".length));
		int insert_at = (int) nodes.length;
		for (int i = 0; i < (int) nodes.length; i++) {
			int other = int.parse(nodes.index(i).path.substring("/dev/hidraw".length));
			if (num < other) {
				insert_at = i;
				break;
			}
		}
		nodes.insert_val((uint) insert_at, node);
	}
	return nodes;
}
}
}
