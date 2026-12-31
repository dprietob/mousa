namespace LogiLinux.Hidpp {

public class FeatureEntry : Object {
	public uint8 index;
	public uint16 id;
	public string name;
	public uint8 version;
	public uint8 type_byte;

	public string to_string() {
		return "%2u: 0x%04X %-28s v%d".printf(this.index, this.id, this.name, this.version);
	}
}

}
