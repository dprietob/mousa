namespace Mousa.Hidpp
{

    public enum WheelMode
    {
        AUTO,    // por pasos, y libre al girarla deprisa
        RATCHET, // siempre por pasos
        FREE;    // siempre libre

        // Nombre en el JSON.
        public string to_name()
        {
            switch (this) {
            case RATCHET: return "ratchet";
            case FREE: return "free";
            default: return "auto";
            }
        }

        // -1 si no es ninguno.
        public static int from_name(string name)
        {
            WheelMode[] all = { AUTO, RATCHET, FREE };
            foreach (WheelMode mode in all) {
                if (mode.to_name() == name) {
                    return mode;
                }
            }
            return -1;
        }
    }

    // Comportamiento de la rueda principal (SMARTSHIFT).
    public class WheelInfo : Object
    {

        // Velocidad a la que se suelta en modo AUTO. Con más, no se suelta.
        public const int MAX_THRESHOLD = 50;

        public WheelMode mode;
        public int threshold;
    }
}
