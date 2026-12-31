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
            case 0x0052: return "Al pulsar la rueda. El desplazamiento no cambia.";
            case Mousa.Hidpp.ControlInfo.CID_THUMB_WHEEL: return "Al girarla con el pulgar.";
            default: return "";
            }
        }

        public static string name_for_cid(uint16 cid)
        {
            switch (cid) {
            // MX Master 3S
            case 0x0050: return "Botón izquierdo";
            case 0x0051: return "Botón derecho";
            case 0x0052: return "Rueda vertical";
            case 0x0053: return "Botón atrás";
            case 0x0056: return "Botón adelante";
            case 0x00C3: return "Botón de gestos";
            case 0x00C4: return "Modo de la rueda";
            case 0x00D7: return "Botón de gesto virtual";
            case Mousa.Hidpp.ControlInfo.CID_THUMB_WHEEL: return "Rueda horizontal";
            // MX Keys: cambio de host
            case 0x00D1: return "Cambiar a host 1";
            case 0x00D2: return "Cambiar a host 2";
            case 0x00D3: return "Cambiar a host 3";
            // MX Keys: fila Fn (posiciones F1-F12 en el volcado del dispositivo)
            case 0x00C7: return "Brillo -";
            case 0x00C8: return "Brillo +";
            case 0x00E0: return "Mission Control";
            case 0x00E1: return "Dashboard / Launchpad";
            case 0x006E: return "Mostrar escritorio";
            case 0x00E2: return "Retroiluminación -";
            case 0x00E3: return "Retroiluminación +";
            case 0x00E4: return "Anterior";
            case 0x00E5: return "Reproducir/Pausar";
            case 0x00E6: return "Siguiente";
            case 0x00E7: return "Silencio";
            case 0x00E8: return "Volumen -";
            case 0x00E9: return "Volumen +";
            // MX Keys: teclas dedicadas
            case 0x000A: return "Calculadora";
            case 0x00BF: return "Captura de pantalla";
            case 0x00EA: return "Menú contextual";
            case 0x006F: return "Bloquear PC";
            case 0x00EC: return "Flecha izquierda";
            case 0x00EB: return "Flecha derecha";
            case 0x00DE: return "Bloqueo Fn";
            case 0x0034: return "Tecla Fn";
            default:
                return "Control 0x%04X".printf(cid);
            }
        }
    }
}
