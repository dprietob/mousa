using Mousa.Hidpp;
using Mousa.Devices;

namespace Mousa.Remapping
{

    // Atiende en un hilo a los dispositivos configurados de un nodo hidraw:
    // uno si es una conexión directa, hasta seis si es un receptor. Detecta
    // cuándo vuelven y les aplica de nuevo el perfil.
    //
    // No sondea a los dispositivos en uso: reacciona a sus avisos, para no
    // impedir que se duerman. Solo insiste, cada vez más espaciado, con los
    // que aún no ha podido configurar.
    public class NodeWorker : Object
    {

        // Un dispositivo configurado del nodo.
        private class Link : Object
        {
            public string device_id;
            public uint8 devnumber;
            public DeviceRemapper? remapper = null;
            // Cuándo intentar configurarlo (0 = no hace falta).
            public int64 due = 0;
            public int failures = 0;
            // Al llegar el momento, mirar antes si conserva la configuración.
            public bool verify_first = false;
        }

        private const int POLL_MS = 250;
        // Tras un aviso de conexión, margen para que el dispositivo arranque
        // y para juntar los avisos que llegan seguidos.
        private const int64 SETTLE_US = 300 * 1000;
        private const int64 MAX_RETRY_US = 60 * 1000000;
        private const int64 RETRY_US = 2 * 1000000;

        // El hilo ha terminado. Se emite desde el propio hilo.
        public signal void finished();

        // El nodo no habla HID++ (las otras interfaces de un receptor).
        public bool unsupported { get; private set; default = false; }

        private NotificationBuffer transport;
        private bool is_receiver;
        private RemapProfile profile;
        private ActionExecutor executor;
        private Link[] links = {};
        private Thread<bool>? thread = null;
        private int running = 1;

        // base_id: «vid:pid» del nodo, como en los identificadores del perfil.
        public NodeWorker(HidppTransport transport, string base_id, bool is_receiver,
            RemapProfile profile, ActionExecutor executor)
        {
            this.transport = new NotificationBuffer(transport);
            this.is_receiver = is_receiver;
            this.profile = profile;
            this.executor = executor;
            foreach (string device_id in profile.device_ids()) {
                var link = new Link();
                link.device_id = device_id;
                link.due = 1;
                if (!is_receiver && device_id == base_id) {
                    link.devnumber = 0xFF;
                } else if (is_receiver && device_id.has_prefix(base_id + "/")) {
                    link.devnumber = (uint8) int.parse(device_id.substring(base_id.length + 1));
                } else {
                    continue;
                }
                this.links += link;
            }
        }

        public bool has_devices()
        {
            return this.links.length > 0;
        }

        public void start()
        {
            this.thread = new Thread<bool>("mousa-node", () => {
                this.run();
                this.finished();
                return true;
            });
        }

        // Restaura los dispositivos y espera a que termine el hilo.
        public void stop()
        {
            AtomicInt.set(ref this.running, 0);
            if (this.thread != null) {
                this.thread.join();
                this.thread = null;
            }
        }

        private bool is_running()
        {
            return AtomicInt.get(ref this.running) != 0;
        }

        private void run()
        {
            if (this.is_receiver) {
                var receiver = new ReceiverClient(this.transport);
                if (!receiver.responds()) {
                    this.unsupported = !this.transport.closed;
                    return;
                }
                if (!receiver.enable_connection_notifications()) {
                    warning("%s: el receptor no activa los avisos de conexión", this.transport.describe);
                }
            }
            while (this.is_running() && !this.transport.closed) {
                foreach (Link link in this.links) {
                    if (link.due != 0 && get_monotonic_time() >= link.due && this.is_running()) {
                        this.connect_device(link);
                    }
                }
                uint8[]? frame = this.transport.next_notification(POLL_MS);
                if (frame != null) {
                    this.dispatch(frame);
                }
            }
            foreach (Link link in this.links) {
                if (link.remapper == null) {
                    continue;
                }
                if (this.transport.closed) {
                    link.remapper.release_all();
                    message("%s: desconectado", link.device_id);
                } else {
                    link.remapper.restore();
                }
            }
        }

        private void connect_device(Link link)
        {
            link.due = 0;
            if (link.verify_first && link.remapper != null && link.remapper.is_still_applied()) {
                link.verify_first = false;
                return;
            }
            link.verify_first = false;
            if (link.remapper != null) {
                link.remapper.release_all();
                link.remapper = null;
            }
            // Cliente nuevo: en el slot puede haber ahora otro dispositivo.
            var client = new Hidpp20Client(this.transport, link.devnumber);
            client.force_long = !this.is_receiver;
            if (client.ping(1500) != null) {
                var remapper = new DeviceRemapper(client, link.device_id, this.profile, this.executor);
                if (remapper.apply()) {
                    link.remapper = remapper;
                    link.failures = 0;
                    message("%s: perfil aplicado (%d controles)",
                        link.device_id, remapper.applied_count());
                    return;
                }
                remapper.restore(); // que no quede a medias
            }
            if (link.failures == 0) {
                message("%s: no responde; se configurará cuando vuelva", link.device_id);
            }
            int64 delay = RETRY_US << int.min(link.failures, 5);
            link.failures++;
            link.due = get_monotonic_time() + int64.min(delay, MAX_RETRY_US);
        }

        private void dispatch(uint8[] frame)
        {
            Link? link = null;
            foreach (Link candidate in this.links) {
                // En conexión directa el dispositivo puede firmar como 0x00.
                if (candidate.devnumber == frame[1] || (!this.is_receiver && frame[1] == 0)) {
                    link = candidate;
                }
            }
            if (link == null) {
                return;
            }
            uint8[] payload = frame[2:frame.length];

            if (this.is_receiver && payload[0] == ReceiverClient.CONNECTION_NOTIFICATION
                && payload.length >= 3) {
                if (ReceiverClient.is_link_up(payload[2])) {
                    this.schedule(link, true);
                } else if (link.remapper != null) {
                    // Dormido, apagado o en otro equipo. Se conserva el
                    // remapper: si solo dormía, sigue siendo válido.
                    link.remapper.release_all();
                }
                return;
            }
            if (link.remapper == null) {
                // Da señales de vida antes de lo previsto.
                if (link.failures > 0) {
                    this.schedule(link, false);
                }
                return;
            }
            if (link.remapper.status_idx >= 0 && payload[0] == link.remapper.status_idx
                && payload.length >= 4 && payload[1] == 0) {
                this.schedule(link, payload[3] != 1);
                return;
            }
            link.remapper.handle(payload);
        }

        private void schedule(Link link, bool verify_first)
        {
            // Si ya había una petición sin comprobación previa, prevalece.
            bool pending = link.due != 0 && link.remapper != null;
            link.verify_first = verify_first && (!pending || link.verify_first);
            link.failures = 0;
            link.due = get_monotonic_time() + SETTLE_US;
        }
    }
}
