/*
 * What a Google account lets apps use, to turn Google Photos off again and to allow what was left out when signing
 * in. SPDX-License-Identifier: LGPL-2.0-or-later
 */
public class OnlineAccounts.PermissionsDialog : Granite.Dialog {
    private const string GOOGLE_PREFIX = "https://www.googleapis.com/auth/";

    public Goa.Object object { get; construct; }

    private Gtk.ListBox list;
    private Gtk.Label message;
    private Gtk.Button allow_button;
    private GoogleScopes? scopes;

    public PermissionsDialog (Goa.Object object) {
        Object (object: object);
    }

    construct {
        title = _("Permissions");
        modal = true;
        default_width = 420;

        var heading = new Gtk.Label (_("What apps can use from %s").printf (object.account.presentation_identity)) {
            wrap = true,
            xalign = 0
        };
        heading.add_css_class ("title-4");

        list = new Gtk.ListBox () {
            selection_mode = NONE
        };
        list.add_css_class ("rich-list");

        var frame = new Gtk.Frame (null) {
            child = list
        };

        message = new Gtk.Label (null) {
            wrap = true,
            xalign = 0,
            visible = false
        };

        var box = new Gtk.Box (VERTICAL, 12) {
            margin_start = 12,
            margin_end = 12
        };
        box.append (heading);
        box.append (frame);
        box.append (message);
        get_content_area ().append (box);

        allow_button = (Gtk.Button) add_button (_("Allow Missing…"), Gtk.ResponseType.APPLY);
        allow_button.visible = false;
        add_button (_("Close"), Gtk.ResponseType.CLOSE);

        response.connect ((id) => {
            if (id == Gtk.ResponseType.APPLY) {
                allow.begin ();
            } else {
                destroy ();
            }
        });

        load.begin ();
    }

    private async void load () {
        string[] granted;
        string[] missing;
        try {
            if (scopes == null) {
                scopes = yield Bus.get_proxy<GoogleScopes> (
                    SESSION,
                    "org.gnome.OnlineAccounts",
                    ((DBusObject) object).get_object_path ()
                );
            }

            yield scopes.get_scopes (out granted, out missing);
        } catch (Error e) {
            show_message (_("The permissions of this account cannot be read: %s").printf (e.message));
            return;
        }

        Gtk.Widget? row;
        while ((row = list.get_first_child ()) != null) {
            list.remove (row);
        }

        var left_out = false;
        left_out |= add_group (_("Mail"), { "https://mail.google.com/" }, granted, missing);
        left_out |= add_group (_("Calendars"), { GOOGLE_PREFIX + "calendar" }, granted, missing);
        left_out |= add_group (
            _("Contacts"), { "https://www.google.com/m8/feeds/", GOOGLE_PREFIX + "carddav" }, granted, missing
        );
        left_out |= add_group (_("Tasks"), { GOOGLE_PREFIX + "tasks" }, granted, missing);
        left_out |= add_group (_("Drive files"), { GOOGLE_PREFIX + "drive" }, granted, missing);
        add_photos (granted, missing);

        allow_button.visible = left_out;
        allow_button.sensitive = true;
    }

    /* A row for one kind of data, when the account offers it. True when part of it was left out. */
    private bool add_group (string name, string[] wanted, string[] granted, string[] missing) {
        var has = 0;
        var lacks = 0;
        foreach (unowned var scope in wanted) {
            if (scope in granted) {
                has++;
            } else if (scope in missing) {
                lacks++;
            }
        }

        if (has + lacks == 0) {
            return false;
        }

        add_row (name, lacks == 0 ? _("Allowed") : _("Not allowed"), null);
        return lacks > 0;
    }

    /* Google Photos is off until an app's Google Photos feature is used, so it is only ever turned off here */
    private void add_photos (string[] granted, string[] missing) {
        var picker = GOOGLE_PREFIX + "photospicker.mediaitems.readonly";
        var append = GOOGLE_PREFIX + "photoslibrary.appendonly";

        string status;
        Gtk.Button? turn_off = null;
        if (picker in granted || append in granted) {
            status = picker in granted && append in granted ? _("Import and add photos")
                : picker in granted ? _("Import photos you pick") : _("Add photos");
            turn_off = new Gtk.Button.with_label (_("Turn Off")) {
                valign = CENTER
            };
            turn_off.clicked.connect (() => {
                turn_off.sensitive = false;
                revoke.begin ();
            });
        } else if (picker in missing || append in missing) {
            status = _("Off. Apps ask when you use a Google Photos feature.");
        } else {
            return;
        }

        add_row (_("Google Photos"), status, turn_off);
    }

    private void add_row (string name, string status, Gtk.Widget? end) {
        var label = new Gtk.Label (name) {
            xalign = 0
        };

        var status_label = new Gtk.Label (status) {
            wrap = true,
            xalign = 0
        };
        status_label.add_css_class ("dim-label");

        var text = new Gtk.Box (VERTICAL, 2) {
            hexpand = true
        };
        text.append (label);
        text.append (status_label);

        var box = new Gtk.Box (HORIZONTAL, 12);
        box.append (text);
        if (end != null) {
            box.append (end);
        }

        list.append (new Gtk.ListBoxRow () { child = box, activatable = false });
    }

    private async void revoke () {
        try {
            yield scopes.revoke ();
        } catch (Error e) {
            show_message (_("Google Photos could not be turned off: %s").printf (e.message));
        }

        yield load ();
    }

    /* Signs the account in again, which offers what was left out */
    private async void allow () {
        allow_button.sensitive = false;
        message.visible = false;
        try {
            yield GoaAccounts.get_default ().reauthorize (object, this);
        } catch (Error e) {
            show_message (_("The account was not signed in again: %s").printf (e.message));
        }

        yield load ();
    }

    private void show_message (string text) {
        message.label = text;
        message.visible = true;
    }
}
