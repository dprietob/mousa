using Mousa.Hidpp;
using Mousa.Devices;
using Mousa.Focus;

namespace Mousa.Remapping
{

    // Coordina el daemon: mantiene un NodeWorker por cada nodo hidraw con
    // dispositivos configurados y vigila /dev para atender a los que se
    // conectan más tarde. Todo ocurre en el hilo principal.
    public class RemapDaemonController : Object
    {

        // Un nodo recién creado tarda un instante en recibir sus permisos.
        private const uint SCAN_DELAY_MS = 500;
        private const uint RETRY_DELAY_MS = 5000;

        // Al cambiar de ventana el foco puede pasar por otras de camino.
        private const uint FOCUS_DELAY_MS = 60;

        private RemapProfile profile;
        private ActionExecutor executor;
        private FileMonitor? monitor = null;
        private uint scan_source = 0;
        private FocusWatcher? focus = null;
        private uint focus_source = 0;
        // Por bus_id: el kernel da uno distinto en cada conexión.
        private HashTable<string, NodeWorker> workers =
            new HashTable<string, NodeWorker>(str_hash, str_equal);
        private GenericSet<string> ignored = new GenericSet<string>(str_hash, str_equal);
        private GenericSet<string> reported = new GenericSet<string>(str_hash, str_equal);

        public RemapDaemonController(RemapProfile profile, ActionExecutor executor)
        {
            this.profile = profile;
            this.executor = executor;
        }

        public void start() throws Error
        {
            this.monitor = File.new_for_path("/dev").monitor_directory(FileMonitorFlags.NONE);
            this.monitor.changed.connect((file, other, event) => {
                if (file.get_basename().has_prefix("hidraw")) {
                    this.schedule_scan(SCAN_DELAY_MS);
                }
            });
            if (this.profile.app_profiles.length > 0) {
                this.focus = new FocusWatcher();
                this.focus.changed.connect(this.on_focus_changed);
                this.focus.start.begin();
            }
            this.scan();
        }

        private void on_focus_changed()
        {
            if (this.focus_source != 0) {
                Source.remove(this.focus_source);
            }
            this.focus_source = Timeout.add(FOCUS_DELAY_MS, () => {
                this.focus_source = 0;
                foreach (NodeWorker worker in this.workers.get_values()) {
                    worker.set_app(this.focus.app);
                }
                return false;
            });
        }

        public void stop()
        {
            if (this.focus != null) {
                this.focus.changed.disconnect(this.on_focus_changed);
            }
            if (this.focus_source != 0) {
                Source.remove(this.focus_source);
                this.focus_source = 0;
            }
            if (this.monitor != null) {
                this.monitor.cancel();
            }
            if (this.scan_source != 0) {
                Source.remove(this.scan_source);
                this.scan_source = 0;
            }
            foreach (NodeWorker worker in this.workers.get_values()) {
                worker.stop();
            }
            this.workers.remove_all();
        }

        private void schedule_scan(uint delay_ms)
        {
            if (this.scan_source != 0) {
                Source.remove(this.scan_source);
            }
            this.scan_source = Timeout.add(delay_ms, () => {
                this.scan_source = 0;
                this.scan();
                return false;
            });
        }

        private void scan()
        {
            bool retry = false;
            Array<HidNode> nodes = DeviceDiscovery.discover();
            for (int i = 0; i < (int) nodes.length; i++) {
                HidNode node = nodes.index(i);
                string key = node.bus_id;
                if (node.vid != 0x046D || this.workers.contains(key) || this.ignored.contains(key)) {
                    continue;
                }
                try {
                    if (!this.add_worker(node)) {
                        this.ignored.add(key);
                    }
                } catch (Error e) {
                    // Avisar solo una vez: se reintenta cada pocos segundos.
                    if (this.reported.add(key)) {
                        warning("%s", e.message);
                    }
                    retry = true;
                }
            }
            if (retry) {
                this.schedule_scan(RETRY_DELAY_MS);
            }
        }

        // false si el perfil no tiene nada para este nodo.
        private bool add_worker(HidNode node) throws Error
        {
            string key = node.bus_id;
            var worker = new NodeWorker(new HidrawTransport(node.path),
                "%04x:%04x".printf(node.vid, node.pid), node.is_receiver(),
                this.profile, this.executor);
            if (!worker.has_devices()) {
                return false;
            }
            worker.finished.connect(() => {
                // Llega desde el hilo del worker.
                Idle.add(() => {
                    this.on_worker_finished(key);
                    return false;
                });
            });
            if (this.focus != null) {
                worker.set_app(this.focus.app);
            }
            this.workers.set(key, worker);
            worker.start();
            return true;
        }

        private void on_worker_finished(string key)
        {
            NodeWorker? worker = this.workers.get(key);
            if (worker == null) {
                return; // ya se ha parado todo
            }
            worker.stop();
            if (worker.unsupported) {
                this.ignored.add(key);
            }
            this.workers.remove(key);
            this.schedule_scan(SCAN_DELAY_MS);
        }
    }
}
