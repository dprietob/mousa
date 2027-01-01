namespace Mousa {

public class Application : Adw.Application {
	public Application() {
		Object(application_id: "io.github.dprietob.mousa", flags: GLib.ApplicationFlags.DEFAULT_FLAGS);
	}

	protected override void activate() {
		var window = new Window(this);
		window.present();
	}
}

}

int main(string[] args)
{
	var app = new Mousa.Application();
	return app.run(args);
}
