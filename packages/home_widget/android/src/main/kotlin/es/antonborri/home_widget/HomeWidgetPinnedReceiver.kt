package es.antonborri.home_widget

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Build
import kotlin.random.Random

/**
 * Receives the success callback of `HomeWidget.requestPinWidget` with `androidPinnedData`: stores
 * the data under the key prefix followed by the id of the placed Widget, then updates that Widget.
 *
 * The plugin declares it, not exported, in its own `AndroidManifest.xml`. Nothing is stored when
 * the user cancels the pin dialog, since the callback is only sent once the Widget is placed.
 */
class HomeWidgetPinnedReceiver : BroadcastReceiver() {
  override fun onReceive(context: Context, intent: Intent) {
    val keyPrefix = intent.getStringExtra(EXTRA_KEY_PREFIX) ?: return
    val data = intent.getStringExtra(EXTRA_DATA) ?: return
    val provider = intent.getStringExtra(EXTRA_PROVIDER) ?: return
    val appWidgetId =
        intent.getIntExtra(
            AppWidgetManager.EXTRA_APPWIDGET_ID,
            AppWidgetManager.INVALID_APPWIDGET_ID,
        )
    if (appWidgetId == AppWidgetManager.INVALID_APPWIDGET_ID) return

    val appWidgetManager = AppWidgetManager.getInstance(context.applicationContext)
    val info = appWidgetManager.getAppWidgetInfo(appWidgetId) ?: return
    if (info.provider.flattenToString() != provider) return

    HomeWidgetPlugin.getData(context).edit().putString("$keyPrefix$appWidgetId", data).commit()

    val updateIntent = Intent().setComponent(info.provider)
    updateIntent.action = AppWidgetManager.ACTION_APPWIDGET_UPDATE
    updateIntent.putExtra(AppWidgetManager.EXTRA_APPWIDGET_IDS, intArrayOf(appWidgetId))
    updateIntent.putExtra(HomeWidgetPlugin.TRIGGERED_FROM_HOME_WIDGET, true)
    context.sendBroadcast(updateIntent)
  }

  companion object {
    private const val EXTRA_KEY_PREFIX = "es.antonborri.home_widget.PINNED_KEY_PREFIX"
    private const val EXTRA_DATA = "es.antonborri.home_widget.PINNED_DATA"
    private const val EXTRA_PROVIDER = "es.antonborri.home_widget.PINNED_PROVIDER"

    /**
     * The callback `requestPinAppWidget` sends once the user placed a Widget of [provider], which
     * stores [data] under [keyPrefix] followed by the id of the new Widget.
     *
     * Extras do not tell `PendingIntent`s apart, so a random request code keeps two pins in flight
     * from sharing one. It is mutable so the launcher can add the Widget id.
     */
    internal fun successCallback(
        context: Context,
        provider: ComponentName,
        keyPrefix: String,
        data: String,
    ): PendingIntent {
      val intent =
          Intent(context, HomeWidgetPinnedReceiver::class.java)
              .putExtra(EXTRA_KEY_PREFIX, keyPrefix)
              .putExtra(EXTRA_DATA, data)
              .putExtra(EXTRA_PROVIDER, provider.flattenToString())
      var flags = PendingIntent.FLAG_ONE_SHOT
      if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
        flags = flags or PendingIntent.FLAG_MUTABLE
      }
      return PendingIntent.getBroadcast(context, Random.nextInt(), intent, flags)
    }
  }
}
