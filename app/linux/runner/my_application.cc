#include "my_application.h"

#include <flutter_linux/flutter_linux.h>

#include "flutter/generated_plugin_registrant.h"

struct _MyApplication {
  GtkApplication parent_instance;
  char** dart_entrypoint_arguments;
};

G_DEFINE_TYPE(MyApplication, my_application, GTK_TYPE_APPLICATION)

static FlValue* read_desktop_font() {
  GtkSettings* settings = gtk_settings_get_default();
  g_autofree gchar* name = nullptr;
  g_object_get(settings, "gtk-font-name", &name, nullptr);
  g_autoptr(FlValue) value = fl_value_new_map();
  if (name == nullptr) return g_steal_pointer(&value);

  g_autoptr(PangoFontDescription) font =
      pango_font_description_from_string(name);
  const gchar* family = pango_font_description_get_family(font);
  double size = static_cast<double>(pango_font_description_get_size(font)) /
                PANGO_SCALE;
  if (family != nullptr && size > 0) {
    double dpi_scale = 1.0;
    if (!pango_font_description_get_size_is_absolute(font)) {
      size *= 96.0 / 72.0;
      double dpi = gdk_screen_get_resolution(gdk_screen_get_default());
      if (dpi <= 0) {
        gint xft_dpi = -1;
        g_object_get(settings, "gtk-xft-dpi", &xft_dpi, nullptr);
        dpi = xft_dpi / 1024.0;
      }
      if (dpi > 0) dpi_scale = dpi / 96.0;
    }
    fl_value_set_string_take(value, "family", fl_value_new_string(family));
    fl_value_set_string_take(value, "size", fl_value_new_float(size));
    fl_value_set_string_take(value, "dpiScale", fl_value_new_float(dpi_scale));
  }
  return g_steal_pointer(&value);
}

static void desktop_font_call(FlMethodChannel*, FlMethodCall* call, gpointer) {
  if (!g_str_equal(fl_method_call_get_name(call), "getFont")) {
    fl_method_call_respond_not_implemented(call, nullptr);
    return;
  }
  g_autoptr(FlValue) value = read_desktop_font();
  fl_method_call_respond_success(call, value, nullptr);
}

static void desktop_font_changed(GObject*, GParamSpec*,
                                 FlMethodChannel* channel) {
  g_autoptr(FlValue) value = read_desktop_font();
  fl_method_channel_invoke_method(channel, "fontChanged", value, nullptr,
                                  nullptr, nullptr);
}

static void register_desktop_font(FlView* view) {
  GtkSettings* settings = gtk_settings_get_default();
  GdkScreen* screen = gdk_screen_get_default();
  g_autoptr(FlStandardMethodCodec) codec = fl_standard_method_codec_new();
  g_autoptr(FlMethodChannel) channel = fl_method_channel_new(
      fl_engine_get_binary_messenger(fl_view_get_engine(view)),
      "one.jiri.easydict/desktop", FL_METHOD_CODEC(codec));
  fl_method_channel_set_method_call_handler(channel, desktop_font_call, nullptr,
                                            nullptr);
  g_signal_connect_object(settings, "notify::gtk-font-name",
                          G_CALLBACK(desktop_font_changed), channel,
                          G_CONNECT_DEFAULT);
  g_signal_connect_object(settings, "notify::gtk-xft-dpi",
                          G_CALLBACK(desktop_font_changed), channel,
                          G_CONNECT_DEFAULT);
  g_signal_connect_object(screen, "notify::resolution",
                          G_CALLBACK(desktop_font_changed), channel,
                          G_CONNECT_DEFAULT);
}

// Called when first Flutter frame received.
static void first_frame_cb(MyApplication* self, FlView* view) {
  gtk_widget_show(gtk_widget_get_toplevel(GTK_WIDGET(view)));
}

// window_manager drops Flutter's own handler, and GTK would then destroy the
// view while the engine still draws into it.
static gboolean window_closed(GtkWidget* window, GdkEvent*,
                              gpointer application) {
  // Quitting may wait for the clipboard manager.
  gtk_widget_hide(window);
  g_application_quit(G_APPLICATION(application));
  return TRUE;
}

// Implements GApplication::activate.
static void my_application_activate(GApplication* application) {
  MyApplication* self = MY_APPLICATION(application);
  GtkWindow* window =
      GTK_WINDOW(gtk_application_window_new(GTK_APPLICATION(application)));

  gtk_window_set_title(window, "EasyDict");
  gtk_window_set_icon_name(window, APPLICATION_ID);
  gtk_window_set_decorated(window, FALSE);
  gtk_window_set_default_size(window, 480, 800);

  g_autoptr(FlDartProject) project = fl_dart_project_new();
  fl_dart_project_set_dart_entrypoint_arguments(
      project, self->dart_entrypoint_arguments);

  FlView* view = fl_view_new(project);
  GdkRGBA background_color;
  // Background defaults to black, override it here if necessary, e.g. #00000000
  // for transparent.
  gdk_rgba_parse(&background_color, "#000000");
  fl_view_set_background_color(view, &background_color);
  gtk_widget_show(GTK_WIDGET(view));
  gtk_container_add(GTK_CONTAINER(window), GTK_WIDGET(view));

  // Show the window when Flutter renders.
  // Requires the view to be realized so we can start rendering.
  g_signal_connect_swapped(view, "first-frame", G_CALLBACK(first_frame_cb),
                           self);
  gtk_widget_realize(GTK_WIDGET(view));

  register_desktop_font(view);
  fl_register_plugins(FL_PLUGIN_REGISTRY(view));
  // The plugin's own handler may still refuse to close.
  g_signal_connect_after(window, "delete-event", G_CALLBACK(window_closed),
                         application);

  gtk_widget_grab_focus(GTK_WIDGET(view));
}

// Implements GApplication::local_command_line.
static gboolean my_application_local_command_line(GApplication* application,
                                                  gchar*** arguments,
                                                  int* exit_status) {
  MyApplication* self = MY_APPLICATION(application);
  // Strip out the first argument as it is the binary name.
  self->dart_entrypoint_arguments = g_strdupv(*arguments + 1);

  g_autoptr(GError) error = nullptr;
  if (!g_application_register(application, nullptr, &error)) {
    g_warning("Failed to register: %s", error->message);
    *exit_status = 1;
    return TRUE;
  }

  g_application_activate(application);
  *exit_status = 0;

  return TRUE;
}

// Implements GApplication::startup.
static void my_application_startup(GApplication* application) {
  // MyApplication* self = MY_APPLICATION(object);

  // Perform any actions required at application startup.

  G_APPLICATION_CLASS(my_application_parent_class)->startup(application);
}

// Implements GApplication::shutdown.
static void my_application_shutdown(GApplication* application) {
  // MyApplication* self = MY_APPLICATION(object);

  // Perform any actions required at application shutdown.

  G_APPLICATION_CLASS(my_application_parent_class)->shutdown(application);
}

// Implements GObject::dispose.
static void my_application_dispose(GObject* object) {
  MyApplication* self = MY_APPLICATION(object);
  g_clear_pointer(&self->dart_entrypoint_arguments, g_strfreev);
  G_OBJECT_CLASS(my_application_parent_class)->dispose(object);
}

static void my_application_class_init(MyApplicationClass* klass) {
  G_APPLICATION_CLASS(klass)->activate = my_application_activate;
  G_APPLICATION_CLASS(klass)->local_command_line =
      my_application_local_command_line;
  G_APPLICATION_CLASS(klass)->startup = my_application_startup;
  G_APPLICATION_CLASS(klass)->shutdown = my_application_shutdown;
  G_OBJECT_CLASS(klass)->dispose = my_application_dispose;
}

static void my_application_init(MyApplication* self) {}

MyApplication* my_application_new() {
  // Set the program name to the application ID, which helps various systems
  // like GTK and desktop environments map this running application to its
  // corresponding .desktop file. This ensures better integration by allowing
  // the application to be recognized beyond its binary name.
  g_set_prgname(APPLICATION_ID);

  return MY_APPLICATION(g_object_new(my_application_get_type(),
                                     "application-id", APPLICATION_ID, "flags",
                                     G_APPLICATION_NON_UNIQUE, nullptr));
}
