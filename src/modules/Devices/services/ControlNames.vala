namespace Mousa.Devices
{

    // Nombres legibles de los controles reprogramables por CID
    // (MX Master 3S y MX Keys comparten tabla sin solapes conflictivos).
    public class ControlNames : Object
    {

        // Aclaración para los controles cuyo nombre no basta, o "".
        public static string hint_for_cid(uint16 cid)
        {
            switch (cid) {
            case 0x0052: return _("When the wheel is pressed. Scrolling does not change.");
            case Mousa.Hidpp.ControlInfo.CID_THUMB_WHEEL: return _("When turned with the thumb.");
            default: return "";
            }
        }

        public static string name_for_cid(uint16 cid)
        {
            switch (cid) {
            // MX Master 3S
            case 0x0050: return _("Left button");
            case 0x0051: return _("Right button");
            case 0x0052: return _("Vertical wheel");
            case 0x0053: return _("Back button");
            case 0x0056: return _("Forward button");
            case 0x00C3: return _("Gesture button");
            case 0x00C4: return _("Wheel mode");
            case 0x00D7: return _("Virtual gesture button");
            case Mousa.Hidpp.ControlInfo.CID_THUMB_WHEEL: return _("Horizontal wheel");
            // MX Keys: cambio de host
            case 0x00D1: return _("Switch to computer 1");
            case 0x00D2: return _("Switch to computer 2");
            case 0x00D3: return _("Switch to computer 3");
            // MX Keys: fila Fn (posiciones F1-F12 en el volcado del dispositivo)
            case 0x00C7: return _("Brightness down");
            case 0x00C8: return _("Brightness up");
            case 0x00E0: return _("Mission Control");
            case 0x00E1: return _("Dashboard / Launchpad");
            case 0x006E: return _("Show desktop");
            case 0x00E2: return _("Backlight down");
            case 0x00E3: return _("Backlight up");
            case 0x00E4: return _("Previous");
            case 0x00E5: return _("Play/Pause");
            case 0x00E6: return _("Next");
            case 0x00E7: return _("Mute");
            case 0x00E8: return _("Volume −");
            case 0x00E9: return _("Volume +");
            // MX Keys: teclas dedicadas
            case 0x000A: return _("Calculator");
            case 0x00BF: return _("Screenshot");
            case 0x00EA: return _("Context menu");
            case 0x006F: return _("Lock computer");
            case 0x00EC: return _("Left arrow");
            case 0x00EB: return _("Right arrow");
            case 0x00DE: return _("Fn Lock");
            case 0x0034: return _("Fn key");
            default:
                return "Control 0x%04X".printf(cid);
            }
        }
    }
}
