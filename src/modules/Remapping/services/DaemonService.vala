namespace Mousa.Remapping
{

    // Control del servicio systemd --user del daemon.
    public class DaemonService : Object
    {

        private const string UNIT = "mousa.service";

        // Reinicia el daemon para que lea la configuración nueva. Devuelve
        // false si el usuario no tiene el servicio en marcha ni habilitado:
        // guardar no debe arrancar algo que no ha activado.
        public static async bool restart_if_used() throws Error
        {
            if (!(yield systemctl("is-active")) && !(yield systemctl("is-enabled"))) {
                return false;
            }
            // Tras varios fallos seguidos systemd rechaza «restart» a secas.
            yield systemctl("reset-failed");
            if (!(yield systemctl("restart"))) {
                throw new IOError.FAILED("systemctl --user restart %s ha fallado", UNIT);
            }
            return true;
        }

        private static async bool systemctl(string verb) throws Error
        {
            var process = new Subprocess(
                SubprocessFlags.STDOUT_SILENCE | SubprocessFlags.STDERR_SILENCE,
                "systemctl", "--user", verb, UNIT);
            yield process.wait_async();
            return process.get_successful();
        }
    }
}
