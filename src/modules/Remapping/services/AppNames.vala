namespace Mousa.Remapping
{

    // Aplicaciones instaladas, por su identificador .desktop.
    public class AppNames : Object
    {

        public static AppInfo[] installed()
        {
            var apps = new GenericArray<AppInfo>();
            foreach (AppInfo app in AppInfo.get_all()) {
                if (app.should_show() && app.get_id() != null) {
                    apps.add(app);
                }
            }
            apps.sort((a, b) => a.get_display_name().collate(b.get_display_name()));
            return apps.data;
        }

        public static string describe(string[] ids)
        {
            var names = new HashTable<string, string>(str_hash, str_equal);
            foreach (AppInfo app in AppInfo.get_all()) {
                if (app.get_id() != null) {
                    names.set(app.get_id(), app.get_display_name());
                }
            }
            string[] result = {};
            foreach (string id in ids) {
                result += names.get(id) ?? id;
            }
            return string.joinv(", ", result);
        }
    }
}
