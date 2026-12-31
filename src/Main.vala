namespace LogiLinux {

public class Application : Adw.Application {
	public Application() {
		Object(application_id: "es.dani.LogiLinux", flags: GLib.ApplicationFlags.DEFAULT_FLAGS);
	}

	protected override void activate() {
		var window = new Window(this);
		window.present();
	}
}

}

int main(string[] args)
{
	var app = new LogiLinux.Application();
	return app.run(args);
}
