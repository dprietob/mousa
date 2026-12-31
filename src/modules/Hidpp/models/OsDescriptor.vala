namespace Mousa.Hidpp
{

    // Descriptor de sistema operativo de MULTIPLATFORM (0x4531):
    // platform, _, os_flags(u16 BE), low(u16), high(u16).
    // os_flags es una máscara con el bit del sistema (Linux 0x0400,
    // MacOS 0x2000, Windows 0x0100, iOS 0x4000, Android 0x1000,
    // WebOS 0x8000, Chrome 0x0800).
    public class OsDescriptor : Object
    {

        public uint8 platform;
        public uint16 os_flags;
        public uint16 low;
        public uint16 high;

        public string os_name()
        {
            if ((this.os_flags & 0x0400) != 0) return "Linux";
            if ((this.os_flags & 0x2000) != 0) return "MacOS";
            if ((this.os_flags & 0x0100) != 0) return "Windows";
            if ((this.os_flags & 0x4000) != 0) return "iOS";
            if ((this.os_flags & 0x1000) != 0) return "Android";
            if ((this.os_flags & 0x8000) != 0) return "WebOS";
            if ((this.os_flags & 0x0800) != 0) return "Chrome";
            return "unknown:0x%04X".printf(this.os_flags);
        }

        public string to_string()
        {
            return "platform=%d os=%s flags=0x%04X".printf(this.platform, this.os_name(), this.os_flags);
        }
    }
}
