using Mousa.Hidpp;
using Mousa.Input;
using Mousa.Remapping;

// Reconexión del daemon contra un receptor simulado con un ratón en el slot 2
// (y otro en el 3). No necesita hardware ni inyecta eventos reales.

class FakeMouse : Object
{
    public const uint8 REPROG = 5;
    public const uint8 STATUS = 4;
    public const uint8 WHEEL = 6;
    public bool online = true;
    public bool[] diverted = { false, false };
    public bool wheel_diverted = false;
    public int diversions = 0; // peticiones de desvío recibidas
    public uint16[] cids = { 0x0053, 0x00C3 };

    public void lose_config()
    {
        this.diverted = { false, false };
        this.wheel_diverted = false;
    }
}

class FakeReceiver : Object, HidppTransport
{
    public FakeMouse[] mice = { new FakeMouse(), new FakeMouse() };
    public int reads = 0;
    public bool hidpp = true;
    // Notificación que se cuela justo antes de la próxima respuesta.
    public uint8[]? interleave = null;
    private AsyncQueue<Bytes> queue = new AsyncQueue<Bytes>();
    private bool _closed = false;

    public string describe { owned get { return "simulado"; } }
    public bool closed { get { return this._closed; } }

    public void unplug()
    {
        this._closed = true;
    }

    public void send(uint8[] data)
    {
        uint8[] frame = data;
        int size = data[0] == 0x10 ? 7 : 20;
        while (frame.length < size) {
            frame += 0;
        }
        this.queue.push(new Bytes(frame));
    }

    public void drain()
    {
        while (this.read_frame(0) != null) {
        }
    }

    public uint8[]? read_frame(int timeout_ms)
    {
        AtomicInt.inc(ref this.reads);
        if (this._closed) {
            return null;
        }
        Bytes? bytes = timeout_ms > 0
            ? this.queue.timeout_pop((uint64) timeout_ms * 1000) : this.queue.try_pop();
        return bytes != null ? bytes.get_data() : null;
    }

    public bool write_frame(uint8[] f)
    {
        if (this._closed) {
            return false;
        }
        if (!this.hidpp) {
            return true;
        }
        if (f[1] == 0xFF) {
            this.send({ 0x10, 0xFF, f[2], f[3], 0, 1, 0 });
            return true;
        }
        if (f[1] < 2 || f[1] > 3 || !this.mice[f[1] - 2].online) {
            this.send({ 0x10, f[1], 0x8F, f[2], f[3], 0x09, 0 });
            return true;
        }
        if (this.interleave != null) {
            this.send(this.interleave);
            this.interleave = null;
        }
        FakeMouse mouse = this.mice[f[1] - 2];
        uint8[] r = { 0x11, f[1], f[2], f[3] };
        int func = f[3] >> 4;
        if (f[2] == 0 && func == 1) {
            r += 4; r += 5; r += f[6];
        } else if (f[2] == 0) {
            int id = (f[4] << 8) | f[5];
            r += (uint8) (id == 0x1B04 ? FakeMouse.REPROG : id == 0x1D4B ? FakeMouse.STATUS
                : id == 0x2150 ? FakeMouse.WHEEL : 0);
        } else if (f[2] == FakeMouse.WHEEL) {
            if (func == 0) {
                r += 0; r += 18; r += 0; r += 120;
            } else if (func == 2) {
                mouse.wheel_diverted = f[4] == 1;
            }
        } else if (f[2] == FakeMouse.REPROG) {
            if (func == 0) {
                r += 2;
            } else if (func == 1) {
                uint16 cid = mouse.cids[f[4]];
                r += (uint8) (cid >> 8); r += (uint8) cid;
                r += 0; r += 0; r += 0x31; r += 0; r += 2; r += 3; r += 1;
            } else {
                int index = f[5] == 0x53 ? 0 : 1;
                r += f[4]; r += f[5];
                if (func == 2) {
                    r += mouse.diverted[index] ? 1 : 0;
                } else {
                    if ((f[6] & 2) != 0) {
                        mouse.diverted[index] = (f[6] & 1) != 0;
                        mouse.diversions++;
                    }
                    r += f[6];
                }
            }
        }
        this.send(r);
        return true;
    }
}

class RecordingExecutor : ActionExecutor
{
    public int presses = 0;
    public int releases = 0;
    public int last_key = 0;

    public RecordingExecutor()
    {
        base(new UinputInjector()); // sin create(): no inyecta nada
    }

    public override void execute_press(RemapAction action)
    {
        this.last_key = action.key_code;
        AtomicInt.inc(ref this.presses);
    }

    public override void execute_release(RemapAction action)
    {
        AtomicInt.inc(ref this.releases);
    }
}

const string PROFILE = """{"mappings":[
 {"device":"046d:c548/2","cid":"0x0053","action":{"type":"mouse_button","button":"BTN_SIDE"}},
 {"device":"046d:c548/2","cid":"thumb_wheel","action":{"type":"none"},
  "gestures":{"up":{"type":"key","key":"KEY_VOLUMEUP"}}},
 {"device":"046d:c548/3","cid":"0x0053","action":{"type":"key","key":"KEY_A"}}],
 "app_profiles":[{"device":"046d:c548/2","name":"Editor","apps":["editor.desktop"],"mappings":[
 {"device":"046d:c548/2","cid":"0x00C3","action":{"type":"key","key":"KEY_B"}}]}]}""";

delegate bool Condition();

void expect(string what, int timeout_ms, Condition condition)
{
    int64 deadline = get_monotonic_time() + (int64) timeout_ms * 1000;
    while (!condition()) {
        if (get_monotonic_time() > deadline) {
            error("FALLO: %s", what);
        }
        Thread.usleep(10000);
    }
    stdout.printf("ok: %s\n", what);
}

int main()
{
    RemapProfile profile;
    try {
        profile = RemapProfile.from_json(PROFILE);
    } catch (Error e) {
        error("perfil: %s", e.message);
    }
    var receiver = new FakeReceiver();
    FakeMouse mouse = receiver.mice[0];
    FakeMouse second = receiver.mice[1];
    mouse.online = false;
    var executor = new RecordingExecutor();
    var worker = new NodeWorker(receiver, "046d:c548", true, profile, executor);
    worker.start();

    expect("configura el presente aunque falte otro", 3000, () => second.diverted[0]);
    mouse.online = true;
    receiver.send({ 0x10, 2, 0x41, 0x10, 0x00, 0x34, 0xB0 });
    expect("configura al aparecer", 2000, () => mouse.diverted[0] && mouse.wheel_diverted);
    Thread.usleep(300000);

    uint8[] press = { 0x11, 2, FakeMouse.REPROG, 0, 0, 0x53 };
    uint8[] release = { 0x11, 2, FakeMouse.REPROG, 0, 0, 0 };
    receiver.send(press);
    receiver.send(release);
    expect("traduce pulsaciones", 1000, () => executor.presses == 1 && executor.releases == 1);
    receiver.send({ 0x11, 3, FakeMouse.REPROG, 0, 0, 0x53 });
    receiver.send({ 0x11, 3, FakeMouse.REPROG, 0, 0, 0 });
    expect("atiende al segundo del mismo receptor", 1000, () => executor.presses == 2 && executor.releases == 2);

    int before = mouse.diversions;
    receiver.send({ 0x10, 2, 0x41, 0x10, 0x40, 0x34, 0xB0 });
    receiver.send({ 0x10, 2, 0x41, 0x10, 0x00, 0x34, 0xB0 });
    Thread.usleep(900000);
    expect("al despertar no reconfigura si no hace falta", 0, () => mouse.diversions == before);

    receiver.send(press);
    expect("pulsado", 1000, () => executor.presses == 3);
    receiver.send({ 0x10, 2, 0x41, 0x10, 0x40, 0x34, 0xB0 });
    expect("suelta lo pulsado al perder el enlace", 1000, () => executor.releases == 3);

    mouse.lose_config();
    receiver.send({ 0x10, 2, 0x41, 0x10, 0x00, 0x34, 0xB0 });
    expect("reconfigura tras apagarse", 2000, () => mouse.diverted[0] && mouse.wheel_diverted);
    Thread.usleep(300000);

    mouse.lose_config();
    receiver.send({ 0x11, 2, FakeMouse.STATUS, 0, 1, 1, 1 });
    expect("reconfigura cuando lo pide el dispositivo", 2000, () => mouse.diverted[0] && mouse.wheel_diverted);
    Thread.usleep(300000);

    // Un evento que llega en mitad de una petición no se pierde.
    int count = executor.presses;
    receiver.interleave = { 0x11, 3, FakeMouse.REPROG, 0, 0, 0x53 };
    receiver.send({ 0x10, 2, 0x41, 0x10, 0x00, 0x34, 0xB0 });
    expect("no pierde eventos durante una petición", 2000, () => executor.presses == count + 1);

    // Perfiles por aplicación.
    Thread.usleep(600000);
    receiver.send({ 0x11, 3, FakeMouse.REPROG, 0, 0, 0 });
    worker.set_app("editor.desktop");
    expect("cambia los desvíos con la aplicación", 1000,
        () => !mouse.diverted[0] && mouse.diverted[1] && !mouse.wheel_diverted);
    expect("no toca a los dispositivos sin perfil propio", 0, () => second.diverted[0]);
    uint8[] press_c3 = { 0x11, 2, FakeMouse.REPROG, 0, 0, 0xC3 };
    receiver.send(press_c3);
    expect("usa la acción de la aplicación", 1000, () => executor.last_key == 48);
    worker.set_app("otra.desktop");
    Thread.usleep(300000);
    expect("no cambia con un botón pulsado", 0, () => mouse.diverted[1]);
    receiver.send(release);
    expect("al soltar vuelve al general", 1000,
        () => mouse.diverted[0] && !mouse.diverted[1] && mouse.wheel_diverted);
    int writes = mouse.diversions;
    worker.set_app("");
    Thread.usleep(300000);
    expect("sin cambio de perfil no escribe nada", 0, () => mouse.diversions == writes);
    mouse.lose_config();
    worker.set_app("editor.desktop");
    receiver.send({ 0x11, 2, FakeMouse.STATUS, 0, 1, 1, 1 });
    expect("al reconectar conserva el de la aplicación", 2000,
        () => !mouse.diverted[0] && mouse.diverted[1]);
    worker.set_app("");
    expect("vuelta al general", 1500, () => mouse.diverted[0] && mouse.wheel_diverted);

    worker.stop();
    expect("al parar restaura los controles", 0,
        () => !mouse.diverted[0] && !mouse.wheel_diverted && !second.diverted[0]);

    // Nodo que desaparece: el hilo termina solo y sin consumir CPU.
    var gone = new FakeReceiver();
    var worker2 = new NodeWorker(gone, "046d:c548", true, profile, executor);
    bool finished = false;
    worker2.finished.connect(() => { finished = true; });
    worker2.start();
    expect("segundo worker", 3000, () => gone.mice[0].diverted[0] && gone.mice[1].diverted[0]);
    Thread.usleep(300000);
    int reads = gone.reads;
    Thread.usleep(1000000);
    expect("en reposo no da vueltas", 0, () => gone.reads - reads <= 30);
    gone.unplug();
    expect("termina al desaparecer el nodo", 1000, () => finished && !worker2.unsupported);
    worker2.stop();

    var mute = new FakeReceiver();
    mute.hidpp = false;
    var worker3 = new NodeWorker(mute, "046d:c548", true, profile, executor);
    worker3.start();
    expect("descarta interfaces sin HID++", 3000, () => worker3.unsupported);
    worker3.stop();
    return 0;
}
