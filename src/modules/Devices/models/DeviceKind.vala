namespace Mousa.Devices
{

    // Tipo de dispositivo según DEVICE_NAME (0x0005), función 2.
    public enum DeviceKind
    {
        KEYBOARD = 0,
        REMOTE = 1,
        NUMPAD = 2,
        MOUSE = 3,
        TOUCHPAD = 4,
        TRACKBALL = 5,
        UNKNOWN = 255;

        public static DeviceKind from_code(int code)
        {
            return code >= 0 && code <= 5 ? (DeviceKind) code : UNKNOWN;
        }

        public string icon_name()
        {
            switch (this) {
            case KEYBOARD:
            case NUMPAD:
                return "input-keyboard-symbolic";
            case TOUCHPAD:
                return "input-touchpad-symbolic";
            case MOUSE:
            case TRACKBALL:
                return "input-mouse-symbolic";
            default:
                return "input-gaming-symbolic";
            }
        }
    }
}
