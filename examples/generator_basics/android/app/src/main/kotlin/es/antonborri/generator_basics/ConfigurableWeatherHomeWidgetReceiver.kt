// GENERATED CODE - DO NOT MODIFY BY HAND
package es.antonborri.generator_basics

import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Bundle
import es.antonborri.home_widget.HomeWidgetGlanceWidgetReceiver
import es.antonborri.home_widget.HomeWidgetPlugin

class ConfigurableWeatherHomeWidgetReceiver :
    HomeWidgetGlanceWidgetReceiver<ConfigurableWeatherHomeWidget>() {
  override val glanceAppWidget = ConfigurableWeatherHomeWidget()

  override fun previewFingerprint(context: Context): String =
      glanceAppWidget.previewFingerprint(context)

  override fun onReceive(context: Context, intent: Intent) {
    if (intent.action == Intent.ACTION_TIME_CHANGED) {
      val manager = AppWidgetManager.getInstance(context)
      onUpdate(context, manager, manager.getAppWidgetIds(ComponentName(context, javaClass)))
      return
    }
    super.onReceive(context, intent)
  }

  override fun onDeleted(context: Context, appWidgetIds: IntArray) {
    super.onDeleted(context, appWidgetIds)
    val editor = HomeWidgetPlugin.getData(context).edit()
    appWidgetIds.forEach { editor.remove(ConfigurableWeatherConfiguration.instanceKey(it)) }
    editor.apply()
  }

  override fun onRestored(context: Context, oldWidgetIds: IntArray, newWidgetIds: IntArray) {
    super.onRestored(context, oldWidgetIds, newWidgetIds)
    val prefs = HomeWidgetPlugin.getData(context)
    val stored = oldWidgetIds.map {
      prefs.getString(ConfigurableWeatherConfiguration.instanceKey(it), null)
    }
    val editor = prefs.edit()
    oldWidgetIds.forEach { editor.remove(ConfigurableWeatherConfiguration.instanceKey(it)) }
    stored.forEachIndexed { index, configuration ->
      val newWidgetId = newWidgetIds.getOrNull(index)
      if (configuration != null && newWidgetId != null) {
        editor.putString(ConfigurableWeatherConfiguration.instanceKey(newWidgetId), configuration)
      }
    }
    editor.apply()
    val manager = AppWidgetManager.getInstance(context)
    val restored = Bundle()
    restored.putBoolean(AppWidgetManager.OPTION_APPWIDGET_RESTORE_COMPLETED, true)
    newWidgetIds.forEach { manager.updateAppWidgetOptions(it, restored) }
  }
}
