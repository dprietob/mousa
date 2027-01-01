namespace Mousa.Remapping
{

    // Perfil que sustituye las acciones del general mientras una de sus
    // aplicaciones está en primer plano. No incluye los ajustes.
    public class AppProfile : Object
    {

        public string device_id;
        public string name;
        // Identificadores .desktop.
        public string[] apps = {};
        public ControlMapping[] mappings = {};
    }
}
