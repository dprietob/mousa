namespace Mousa.Hidpp
{

    // Un control reprogramable (botón del ratón o tecla especial del teclado)
    // según REPROG_CONTROLS_V4: GetControl devuelve
    // cid, task_id, flags1, pos, group, group_mask, flags2 (flags1 | flags2<<8).
    public class ControlInfo : Object
    {

        // Bits de flags (capacidades del control)
        public const uint16 FLAG_MSE = 0x0001;
        public const uint16 FLAG_IS_FN = 0x0002;
        public const uint16 FLAG_NONSTANDARD = 0x0004;
        public const uint16 FLAG_FN_SENSITIVE = 0x0008;
        public const uint16 FLAG_REPROGRAMMABLE = 0x0010;
        public const uint16 FLAG_DIVERTABLE = 0x0020;
        public const uint16 FLAG_PERSISTENTLY_DIVERTABLE = 0x0040;
        public const uint16 FLAG_VIRTUAL = 0x0080;
        public const uint16 FLAG_RAW_XY = 0x0100;
        public const uint16 FLAG_FORCE_RAW_XY = 0x0200;
        public const uint16 FLAG_ANALYTICS = 0x0400;
        public const uint16 FLAG_RAW_WHEEL = 0x0800;

        // Bits de mapping flags (informe actual, Get/SetCidReporting)
        public const uint16 MAPPING_DIVERTED = 0x0001;
        public const uint16 MAPPING_PERSISTENTLY_DIVERTED = 0x0004;
        public const uint16 MAPPING_RAW_XY = 0x0010;
        public const uint16 MAPPING_FORCE_RAW_XY = 0x0040;

        // Identificador propio para la rueda del pulgar: no está en la tabla
        // de controles del dispositivo (tiene su feature, THUMB_WHEEL 0x2150)
        // y sus dos sentidos de giro se guardan como gestos up/down.
        public const uint16 CID_THUMB_WHEEL = 0xFF50;
        public const uint16 CID_GESTURE_BUTTON = 0x00C3;

        public uint8 index;
        public uint16 cid;
        public uint16 task_id;
        public uint16 flags;
        public uint8 pos;
        public uint8 group;
        public uint8 group_mask;

        // Estado actual (GetCidReporting); mapped_to == cid si no hay remapeo.
        public uint16 mapping_flags;
        public uint16 mapped_to;

        public bool has_flag(uint16 flag)
        {
            return (this.flags & flag) != 0;
        }

        public bool is_diverted()
        {
            return (this.mapping_flags & MAPPING_DIVERTED) != 0;
        }

        public string to_string()
        {
            return "%2u cid=0x%04X task=0x%04X flags=0x%04X pos=%d group=%d mask=0x%02X mapping=0x%04X mapped=0x%04X"
                .printf(this.index, this.cid, this.task_id, this.flags, this.pos, this.group,
                    this.group_mask, this.mapping_flags, this.mapped_to);
        }
    }
}
