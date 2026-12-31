namespace Mousa.Remapping
{

    // Asignación de un control de un dispositivo a una acción.
    // device_id: «046d:b35b» en directo (BT/USB), «046d:c548/2» en slot del Bolt.
    public class ControlMapping : Object
    {

        public string device_id { get; set; default = ""; }
        public uint16 cid { get; set; default = 0; }
        public RemapAction action { get; set; }
        // Acciones por dirección si se mantiene pulsado y se mueve el ratón.
        public GestureActions gestures { get; set; default = null; }

        public ControlMapping(string device_id, uint16 cid, RemapAction action)
        {
            this.device_id = device_id;
            this.cid = cid;
            this.action = action;
        }

        public string to_string()
        {
            return "%s cid=0x%04X -> %s".printf(this.device_id, this.cid, this.action.to_string());
        }
    }
}
