package es.antonborri.home_widget

import android.app.Activity
import android.app.AlarmManager
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProviderInfo
import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.util.Log
import androidx.core.os.BundleCompat
import androidx.lifecycle.Lifecycle
import androidx.lifecycle.LifecycleEventObserver
import androidx.lifecycle.LifecycleOwner
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.MethodChannel.MethodCallHandler
import io.flutter.plugin.common.MethodChannel.Result
import io.flutter.plugin.common.PluginRegistry
import java.util.concurrent.Executor
import java.util.concurrent.LinkedBlockingQueue
import java.util.concurrent.ThreadPoolExecutor
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicInteger
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

/** HomeWidgetPlugin */
class HomeWidgetPlugin :
    FlutterPlugin,
    MethodCallHandler,
    ActivityAware,
    EventChannel.StreamHandler,
    PluginRegistry.NewIntentListener,
    ActivityPluginBinding.OnSaveInstanceStateListener {
  private lateinit var channel: MethodChannel
  private lateinit var eventChannel: EventChannel
  private lateinit var context: Context

  private var activity: Activity? = null
  private var receiver: BroadcastReceiver? = null

  private var launchIntent: Intent? = null
  private var launching = false
  private var activityLifecycle: Lifecycle? = null
  private val launchObserver = LifecycleEventObserver { _, event ->
    if (event == Lifecycle.Event.ON_RESUME) launching = false
  }

  private val doubleLongPrefix: String = "home_widget.double."

  override fun onAttachedToEngine(flutterPluginBinding: FlutterPlugin.FlutterPluginBinding) {
    channel = MethodChannel(flutterPluginBinding.binaryMessenger, "home_widget")
    channel.setMethodCallHandler(this)

    eventChannel = EventChannel(flutterPluginBinding.binaryMessenger, "home_widget/updates")
    eventChannel.setStreamHandler(this)
    context = flutterPluginBinding.applicationContext

    HomeWidgetPreviews.registerAll(context)
  }

  override fun onMethodCall(call: MethodCall, result: Result) {
    when (call.method) {
      "saveWidgetData" -> {
        if (call.hasArgument("id") && call.hasArgument("data")) {
          val id = call.argument<String>("id")
          val data = call.argument<Any>("data")
          when (data) {
            null,
            is Boolean,
            is Float,
            is String,
            is Double,
            is Int,
            is Long -> {}
            else ->
                return result.error(
                    "-10",
                    "Invalid Type ${data::class.java.simpleName}. Supported types are Boolean, Float, String, Double, Long",
                    IllegalArgumentException(),
                )
          }
          runOnDataQueue(result) {
            val prefs = context.getSharedPreferences(PREFERENCES, Context.MODE_PRIVATE).edit()
            if (data != null) {
              if (data is Double) {
                prefs.putBoolean("$doubleLongPrefix$id", true)
              } else {
                prefs.remove("$doubleLongPrefix$id")
              }
              when (data) {
                is Boolean -> prefs.putBoolean(id, data)
                is Float -> prefs.putFloat(id, data)
                is String -> prefs.putString(id, data)
                is Double -> prefs.putLong(id, java.lang.Double.doubleToRawLongBits(data))
                is Int -> prefs.putInt(id, data)
                is Long -> prefs.putLong(id, data)
              }
            } else {
              prefs.remove(id)
              prefs.remove("$doubleLongPrefix$id")
            }
            prefs.commit()
          }
        } else {
          result.error(
              "-1",
              "InvalidArguments saveWidgetData must be called with id and data",
              IllegalArgumentException(),
          )
        }
      }
      "getWidgetData" -> {
        if (call.hasArgument("id")) {
          val id = call.argument<String>("id")
          val defaultValue = call.argument<Any>("defaultValue")

          runOnDataQueue(result) {
            val prefs = context.getSharedPreferences(PREFERENCES, Context.MODE_PRIVATE)

            val value = prefs.all[id] ?: defaultValue

            if (value is Long && prefs.getBoolean("$doubleLongPrefix$id", false)) {
              java.lang.Double.longBitsToDouble(value)
            } else {
              value
            }
          }
        } else {
          result.error(
              "-2",
              "InvalidArguments getWidgetData must be called with id",
              IllegalArgumentException(),
          )
        }
      }
      "updateWidget" -> {
        val javaClass = resolveWidgetClass(call, result, "-3") ?: return
        runAfterPendingData(result) {
          val intent = Intent(context, javaClass)
          intent.action = AppWidgetManager.ACTION_APPWIDGET_UPDATE
          val ids: IntArray =
              AppWidgetManager.getInstance(context.applicationContext)
                  .getAppWidgetIds(ComponentName(context, javaClass))
          intent.putExtra(AppWidgetManager.EXTRA_APPWIDGET_IDS, ids)
          intent.putExtra(HomeWidgetPlugin.TRIGGERED_FROM_HOME_WIDGET, true)
          context.sendBroadcast(intent)
          true
        }
      }
      "updateWidgetPreview" -> {
        val javaClass = resolveWidgetClass(call, result, "-8") ?: return
        CoroutineScope(Dispatchers.Default).launch {
          val updated = runCatching { HomeWidgetPreviews.update(context, javaClass) }
          withContext(Dispatchers.Main) {
            updated.fold(
                { result.success(it) },
                {
                  result.error(
                      "-8",
                      "Failed to update the preview of ${javaClass.name}: ${it.message}",
                      it,
                  )
                },
            )
          }
        }
      }
      "scheduleWidgetUpdates" -> {
        val javaClass = resolveWidgetClass(call, result, "-6") ?: return
        val updateTimes =
            call.argument<List<Number>>("updateTimes")?.map { it.toLong() } ?: emptyList()
        HomeWidgetScheduler.schedule(context, javaClass.name, updateTimes)
        result.success(true)
      }
      "cancelScheduledWidgetUpdates" -> {
        val javaClass = resolveWidgetClass(call, result, "-7") ?: return
        HomeWidgetScheduler.cancel(context, javaClass.name)
        result.success(true)
      }
      "canScheduleExactWidgetUpdates" -> {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) {
          return result.success(true)
        }
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager
        return result.success(alarmManager?.canScheduleExactAlarms() ?: false)
      }
      "setAppGroupId" -> {
        result.success(true)
      }
      "initiallyLaunchedFromHomeWidget" -> {
        val intent = launchIntent
        return if (intent?.action == HomeWidgetLaunchIntent.HOME_WIDGET_LAUNCH_ACTION) {
          result.success(intent.data?.toString() ?: "")
        } else {
          result.success(null)
        }
      }
      "initiallyLaunchedFromHomeWidgetConfigure" -> {
        if (activity?.intent?.action?.equals(AppWidgetManager.ACTION_APPWIDGET_CONFIGURE) == true) {
          val id =
              activity
                  ?.intent
                  ?.getIntExtra(
                      AppWidgetManager.EXTRA_APPWIDGET_ID,
                      AppWidgetManager.INVALID_APPWIDGET_ID,
                  )
          if (id != null && id != AppWidgetManager.INVALID_APPWIDGET_ID) {
            activity!!.setResult(Activity.RESULT_CANCELED)
            return result.success(id.toString())
          }
        }
        return result.success(null)
      }
      "finishHomeWidgetConfigure" -> {
        if (activity?.intent?.action?.equals(AppWidgetManager.ACTION_APPWIDGET_CONFIGURE) == true) {
          val id =
              activity
                  ?.intent
                  ?.getIntExtra(
                      AppWidgetManager.EXTRA_APPWIDGET_ID,
                      AppWidgetManager.INVALID_APPWIDGET_ID,
                  )
          if (id != null && id != AppWidgetManager.INVALID_APPWIDGET_ID) {
            activity!!.setResult(
                Activity.RESULT_OK,
                Intent().putExtra(AppWidgetManager.EXTRA_APPWIDGET_ID, id),
            )
            activity!!.finish()
          }
        }
        return result.success(null)
      }
      "registerBackgroundCallback" -> {
        val arguments = (call.arguments as Iterable<*>).toList()
        val dispatcher = (arguments.getOrNull(0) as? Number)?.toLong()
        val callback = (arguments.getOrNull(1) as? Number)?.toLong()
        if (dispatcher == null || callback == null) {
          return result.error(
              "-9",
              "InvalidArguments registerBackgroundCallback must be called with a top-level or static callback",
              null,
          )
        }
        val key = arguments.getOrNull(2) as? String
        saveCallbackHandle(context, dispatcher, callback, key)
        return result.success(true)
      }
      "isRequestPinWidgetSupported" -> {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) {
          return result.success(false)
        }

        val appWidgetManager = AppWidgetManager.getInstance(context.applicationContext)
        return result.success(appWidgetManager.isRequestPinAppWidgetSupported)
      }
      "requestPinWidget" -> {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) {
          return result.success(null)
        }

        val javaClass = resolveWidgetClass(call, result, "-4") ?: return
        val myProvider = ComponentName(context, javaClass)

        val appWidgetManager = AppWidgetManager.getInstance(context.applicationContext)

        if (appWidgetManager.isRequestPinAppWidgetSupported) {
          val keyPrefix = call.argument<String>("pinnedDataKeyPrefix")
          val data = call.argument<String>("pinnedData")
          val successCallback =
              if (keyPrefix != null && data != null) {
                HomeWidgetPinnedReceiver.successCallback(context, myProvider, keyPrefix, data)
              } else {
                null
              }
          appWidgetManager.requestPinAppWidget(myProvider, null, successCallback)
        }

        return result.success(null)
      }
      "getInstalledWidgets" -> {
        try {
          val pinnedWidgetInfoList = getInstalledWidgets(context)
          result.success(pinnedWidgetInfoList)
        } catch (e: Exception) {
          result.error("-5", "Failed to get installed widgets: ${e.message}", null)
        }
      }
      else -> {
        result.notImplemented()
      }
    }
  }

  /**
   * Runs [block] on the queue that serializes all access to the Widget data and completes [result]
   * with its outcome on the main thread.
   *
   * Saving and reading share the queue, so they take effect in the order they were called in, and
   * none of the disk access happens on the main thread.
   */
  private fun runOnDataQueue(result: Result, block: () -> Any?) {
    pendingDataTasks.incrementAndGet()
    dataQueue.execute {
      val outcome = runCatching(block)
      pendingDataTasks.decrementAndGet()
      mainHandler.post {
        outcome
            .mapCatching { result.success(it) }
            .onFailure { result.error("error", it.message, Log.getStackTraceString(it)) }
      }
    }
  }

  /**
   * Runs [block], which does not touch the disk, after everything that is waiting on the data
   * queue.
   *
   * With nothing waiting it runs right away, so a call that is not awaited still takes effect
   * before the caller goes on, for example before a background task ends.
   */
  private fun runAfterPendingData(result: Result, block: () -> Any?) {
    if (pendingDataTasks.get() == 0) {
      result.success(block())
    } else {
      runOnDataQueue(result, block)
    }
  }

  /**
   * Resolves the AppWidgetProvider the call refers to.
   *
   * Returns `null` after completing [result] with [errorCode] when no name was given or no such
   * class exists.
   */
  private fun resolveWidgetClass(call: MethodCall, result: Result, errorCode: String): Class<*>? {
    val qualifiedName = call.argument<String>("qualifiedAndroidName")
    val className = call.argument<String>("android") ?: call.argument<String>("name")
    if (qualifiedName == null && className == null) {
      result.error(
          errorCode,
          "InvalidArguments ${call.method} must be called with one of the 'qualifiedAndroidName', 'androidName' or 'name' parameters",
          IllegalArgumentException("Missing widget class name"),
      )
      return null
    }
    val resolvedName = qualifiedName ?: "${context.packageName}.${className}"
    return try {
      Class.forName(resolvedName)
    } catch (classException: ClassNotFoundException) {
      val hint =
          if (qualifiedName != null) {
            "Argument 'qualifiedAndroidName' must be the fully qualified class name of the AppWidgetProvider you wish to update"
          } else {
            "Argument 'name' must be the class name of the AppWidgetProvider you wish to update; it is resolved against the application id '${context.packageName}'. Pass 'qualifiedAndroidName' if the provider lives in a different package"
          }
      result.error(errorCode, "No Widget found with Name $resolvedName. $hint", classException)
      null
    }
  }

  private fun getInstalledWidgets(context: Context): List<Map<String, Any>> {
    val pinnedWidgetInfoList = mutableListOf<Map<String, Any>>()
    val appWidgetManager = AppWidgetManager.getInstance(context.applicationContext)
    val installedProviders =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
          appWidgetManager.getInstalledProvidersForPackage(context.packageName, null)
        } else {
          appWidgetManager.installedProviders.filter {
            it.provider.packageName == context.packageName
          }
        }
    for (provider in installedProviders) {
      val widgetIds = appWidgetManager.getAppWidgetIds(provider.provider)
      for (widgetId in widgetIds) {
        val widgetInfo = appWidgetManager.getAppWidgetInfo(widgetId)
        pinnedWidgetInfoList.add(widgetInfoToMap(widgetId, widgetInfo))
      }
    }
    return pinnedWidgetInfoList
  }

  private fun widgetInfoToMap(widgetId: Int, widgetInfo: AppWidgetProviderInfo): Map<String, Any> {
    val label =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.LOLLIPOP) {
          widgetInfo.loadLabel(context.packageManager).toString()
        } else {
          @Suppress("DEPRECATION") widgetInfo.label
        }

    return mapOf(
        WIDGET_INFO_KEY_WIDGET_ID to widgetId,
        WIDGET_INFO_KEY_ANDROID_CLASS_NAME to widgetInfo.provider.shortClassName,
        WIDGET_INFO_KEY_LABEL to label,
    )
  }

  override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
    channel.setMethodCallHandler(null)
  }

  companion object {
    internal const val PREFERENCES = "HomeWidgetPreferences"

    /**
     * [HomeWidgetScheduler] stores its `scheduledUpdates.<provider>` entries in this same file, so
     * its keys share this namespace.
     */
    internal const val INTERNAL_PREFERENCES = "InternalHomeWidgetPreferences"

    private const val CALLBACK_DISPATCHER_HANDLE = "callbackDispatcherHandle"
    private const val CALLBACK_HANDLE = "callbackHandle"

    private const val WIDGET_INFO_KEY_WIDGET_ID = "widgetId"
    private const val WIDGET_INFO_KEY_ANDROID_CLASS_NAME = "androidClassName"
    private const val WIDGET_INFO_KEY_LABEL = "label"

    const val TRIGGERED_FROM_HOME_WIDGET = "triggeredFromHomeWidget"

    private const val SAVED_STATE_KEY = "es.antonborri.home_widget.savedState"
    private const val LAUNCH_INTENT_KEY = "es.antonborri.home_widget.launchIntent"

    private val mainHandler = Handler(Looper.getMainLooper())

    /**
     * A single thread shared by every engine of the process, so the main and the background isolate
     * write in one order.
     */
    private val dataQueue: Executor =
        ThreadPoolExecutor(1, 1, 30, TimeUnit.SECONDS, LinkedBlockingQueue()) {
              Thread(it, "home_widget-data")
            }
            .apply { allowCoreThreadTimeOut(true) }

    private val pendingDataTasks = AtomicInteger()

    private fun callbackHandleKey(key: String?): String =
        if (key == null) CALLBACK_HANDLE else "$CALLBACK_HANDLE.$key"

    private fun saveCallbackHandle(context: Context, dispatcher: Long, handle: Long, key: String?) {
      context
          .getSharedPreferences(INTERNAL_PREFERENCES, Context.MODE_PRIVATE)
          .edit()
          .putLong(CALLBACK_DISPATCHER_HANDLE, dispatcher)
          .putLong(callbackHandleKey(key), handle)
          .apply()
    }

    fun getDispatcherHandle(context: Context): Long =
        context
            .getSharedPreferences(INTERNAL_PREFERENCES, Context.MODE_PRIVATE)
            .getLong(CALLBACK_DISPATCHER_HANDLE, 0)

    fun getHandle(context: Context): Long =
        context
            .getSharedPreferences(INTERNAL_PREFERENCES, Context.MODE_PRIVATE)
            .getLong(CALLBACK_HANDLE, 0)

    /**
     * The handle of the callback registered for [key], or the one of the default callback when
     * [key] is `null` or has no callback of its own.
     */
    fun getHandle(context: Context, key: String?): Long {
      if (key == null) return getHandle(context)
      val preferences = context.getSharedPreferences(INTERNAL_PREFERENCES, Context.MODE_PRIVATE)
      val handle = preferences.getLong(callbackHandleKey(key), 0)
      return if (handle != 0L) handle else preferences.getLong(CALLBACK_HANDLE, 0)
    }

    fun getData(context: Context): SharedPreferences =
        context.getSharedPreferences(PREFERENCES, Context.MODE_PRIVATE)
  }

  override fun onAttachedToActivity(binding: ActivityPluginBinding) {
    activity = binding.activity
    launchIntent =
        binding.activity.intent?.takeIf {
          it.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY == 0
        }
    stopObservingLaunch()
    activityLifecycle = (binding.activity as? LifecycleOwner)?.lifecycle
    launching = activityLifecycle != null
    activityLifecycle?.addObserver(launchObserver)
    binding.addOnNewIntentListener(this)
    binding.addOnSaveStateListener(this)
  }

  override fun onDetachedFromActivityForConfigChanges() {
    unregisterReceiver()
    stopObservingLaunch()
    activity = null
  }

  override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) {
    activity = binding.activity
    binding.addOnNewIntentListener(this)
    binding.addOnSaveStateListener(this)
  }

  override fun onSaveInstanceState(bundle: Bundle) {
    bundle.putBoolean(SAVED_STATE_KEY, true)
    if (activity?.isChangingConfigurations == true) {
      bundle.putParcelable(LAUNCH_INTENT_KEY, launchIntent)
    }
  }

  override fun onRestoreInstanceState(bundle: Bundle?) {
    if (bundle?.getBoolean(SAVED_STATE_KEY) != true) return
    launchIntent = BundleCompat.getParcelable(bundle, LAUNCH_INTENT_KEY, Intent::class.java)
  }

  override fun onDetachedFromActivity() {
    unregisterReceiver()
    stopObservingLaunch()
    launchIntent = null
    activity = null
  }

  private fun stopObservingLaunch() {
    activityLifecycle?.removeObserver(launchObserver)
    activityLifecycle = null
    launching = false
  }

  override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
    receiver = createReceiver(events)
  }

  override fun onCancel(arguments: Any?) {
    unregisterReceiver()
    receiver = null
  }

  private fun createReceiver(events: EventChannel.EventSink?): BroadcastReceiver {
    return object : BroadcastReceiver() {
      override fun onReceive(context: Context?, intent: Intent?) {
        if (intent?.action.equals(HomeWidgetLaunchIntent.HOME_WIDGET_LAUNCH_ACTION)) {
          events?.success(intent?.data?.toString() ?: true)
        }
      }
    }
  }

  private fun unregisterReceiver() {
    try {
      if (receiver != null) {
        context.unregisterReceiver(receiver)
      }
    } catch (e: IllegalArgumentException) {
      // Receiver not registered
    }
  }

  override fun onNewIntent(intent: Intent): Boolean {
    val receiver = receiver
    if (receiver == null) {
      if (launching && intent.action == HomeWidgetLaunchIntent.HOME_WIDGET_LAUNCH_ACTION) {
        launchIntent = intent
      }
      return false
    }
    receiver.onReceive(context, intent)
    return true
  }
}
