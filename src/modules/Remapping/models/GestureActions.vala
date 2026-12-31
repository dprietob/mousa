namespace Mousa.Remapping
{

    // Acciones por dirección de un gesto (mantener el control pulsado y
    // mover el ratón). Cada dirección es opcional (null = sin acción).
    public class GestureActions : Object
    {

        public RemapAction up { get; set; default = null; }
        public RemapAction down { get; set; default = null; }
        public RemapAction left { get; set; default = null; }
        public RemapAction right { get; set; default = null; }
    }
}
