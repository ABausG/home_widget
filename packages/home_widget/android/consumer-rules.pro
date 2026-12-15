# Glance creates an ActionCallback through its no-argument constructor by
# reflection. The rule Glance ships keeps the classes, but R8 in full mode (the
# default since AGP 8) keeps a constructor only when a rule names it.
-keepclassmembers class * implements androidx.glance.appwidget.action.ActionCallback {
  <init>();
}

# Widgets are looked up by their class name, for example in
# HomeWidget.updateWidget.
-keep public class * extends android.appwidget.AppWidgetProvider {
  <init>();
}
-keep public class * extends androidx.glance.appwidget.GlanceAppWidgetReceiver {
  <init>();
}
