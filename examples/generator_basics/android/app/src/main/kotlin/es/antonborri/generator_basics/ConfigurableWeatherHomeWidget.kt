// GENERATED CODE - DO NOT MODIFY BY HAND
//
// This is a placeholder Glance (Jetpack Compose) widget.
package es.antonborri.generator_basics

import android.content.Context
import android.text.format.DateFormat as AndroidDateFormat
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.unit.DpSize
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.core.os.ConfigurationCompat
import androidx.glance.GlanceId
import androidx.glance.GlanceModifier
import androidx.glance.GlanceTheme
import androidx.glance.LocalSize
import androidx.glance.action.actionStartActivity
import androidx.glance.action.clickable
import androidx.glance.appwidget.GlanceAppWidget
import androidx.glance.appwidget.GlanceAppWidgetManager
import androidx.glance.appwidget.SizeMode
import androidx.glance.appwidget.provideContent
import androidx.glance.background
import androidx.glance.currentState
import androidx.glance.layout.Alignment
import androidx.glance.layout.Box
import androidx.glance.layout.Column
import androidx.glance.layout.Row
import androidx.glance.layout.Spacer
import androidx.glance.layout.fillMaxSize
import androidx.glance.layout.fillMaxWidth
import androidx.glance.layout.padding
import androidx.glance.text.FontWeight
import androidx.glance.text.Text
import androidx.glance.text.TextStyle
import es.antonborri.home_widget.HomeWidgetGlanceState
import es.antonborri.home_widget.HomeWidgetGlanceStateDefinition
import es.antonborri.home_widget.HomeWidgetPlugin
import java.text.NumberFormat
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import java.util.TimeZone

class ConfigurableWeatherHomeWidget : GlanceAppWidget() {
  override val stateDefinition = HomeWidgetGlanceStateDefinition()

  override val sizeMode =
      SizeMode.Responsive(
          setOf(
              DpSize(110.dp, 110.dp),
              DpSize(250.dp, 110.dp),
              DpSize(250.dp, 250.dp),
              DpSize(530.dp, 250.dp),
              DpSize(250.dp, 530.dp),
          )
      )
  override val previewSizeMode = sizeMode

  override suspend fun provideGlance(context: Context, id: GlanceId) {
    val hwAppWidgetId = GlanceAppWidgetManager(context).getAppWidgetId(id)
    provideContent {
      val hwState: HomeWidgetGlanceState = currentState()
      val hwConfiguration =
          remember(hwState) {
            ConfigurableWeatherConfiguration.forWidget(hwState.preferences, hwAppWidgetId)
          }
      WidgetContent(context, hwState, hwConfiguration)
    }
  }

  override suspend fun providePreview(context: Context, widgetCategory: Int) {
    val hwPreferences = HomeWidgetPlugin.getData(context)
    provideContent {
      WidgetContent(
          context,
          HomeWidgetGlanceState(hwPreferences),
          ConfigurableWeatherConfiguration.preview(hwPreferences),
      )
    }
  }

  fun previewFingerprint(context: Context): String {
    val hwLocales = hwCurrentLocales(context)
    val hwPreviewConfiguration =
        ConfigurableWeatherConfiguration.preview(HomeWidgetPlugin.getData(context))
    return listOf(
            "9f9e4ea7",
            hwLocales.joinToString(","),
            hwPreviewConfiguration.toString(),
        )
        .joinToString("|")
  }

  @Composable
  private fun WidgetContent(
      context: Context,
      currentState: HomeWidgetGlanceState,
      hwConfiguration: ConfigurableWeatherConfiguration,
  ) {
    GlanceTheme {
      Box(
          modifier =
              GlanceModifier.background(GlanceTheme.colors.widgetBackground)
                  .padding(16.dp)
                  .fillMaxSize()
                  .clickable(onClick = actionStartActivity<MainActivity>()),
          contentAlignment = Alignment.Center,
      ) {
        if (hwConfiguration.city != null) {
          when (LocalSize.current) {
            DpSize(250.dp, 110.dp),
            DpSize(250.dp, 250.dp),
            DpSize(530.dp, 250.dp),
            DpSize(250.dp, 530.dp) -> {
              Row(modifier = GlanceModifier.fillMaxWidth(), verticalAlignment = Alignment.Top) {
                Column(horizontalAlignment = Alignment.Start) {
                  if (hwConfiguration.label != null) {
                    Text(
                        text = (hwConfiguration.label ?: ""),
                        style =
                            TextStyle(
                                color = GlanceTheme.colors.onSurface,
                                fontSize = 18.sp,
                                fontWeight = FontWeight.Medium,
                            ),
                    )
                  } else {
                    Text(
                        text = (hwConfiguration.city?.title ?: ""),
                        style =
                            TextStyle(
                                color = GlanceTheme.colors.onSurface,
                                fontSize = 18.sp,
                                fontWeight = FontWeight.Medium,
                            ),
                    )
                  }
                  Row(
                      modifier = GlanceModifier.padding(top = 4.0.dp),
                      verticalAlignment = Alignment.CenterVertically,
                  ) {
                    Text(
                        text =
                            (when (hwConfiguration.unit) {
                                  "celsius" -> hwConfiguration.city?.temperature
                                  "fahrenheit" -> hwConfiguration.city?.temperatureFahrenheit
                                  else -> null
                                })
                                ?.let {
                                  hwFormatDecimal(it, null, 0, true, hwFormatLocale(context))
                                } ?: "",
                        style = TextStyle(color = GlanceTheme.colors.onSurface),
                    )
                    Text(
                        text =
                            when (hwConfiguration.unit) {
                              "celsius" -> "°C"
                              "fahrenheit" -> "°F"
                              else -> ""
                            },
                        style = TextStyle(color = GlanceTheme.colors.onSurface),
                    )
                  }
                  Text(
                      modifier = GlanceModifier.padding(top = 4.0.dp),
                      text = (hwConfiguration.city?.condition ?: ""),
                      style =
                          TextStyle(
                              color = GlanceTheme.colors.onSurface,
                              fontSize = 12.sp,
                              fontWeight = FontWeight.Normal,
                          ),
                  )
                  if (hwConfiguration.showFeelsLike == true) {
                    Row(
                        modifier = GlanceModifier.padding(top = 4.0.dp),
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                      Text(
                          text =
                              context.getString(
                                  R.string.home_widget_configurable_weather_t_c7edc19f
                              ),
                          style =
                              TextStyle(
                                  color = GlanceTheme.colors.onSurfaceVariant,
                                  fontSize = 12.sp,
                                  fontWeight = FontWeight.Normal,
                              ),
                      )
                      Row(
                          modifier = GlanceModifier.padding(start = 4.0.dp),
                          verticalAlignment = Alignment.CenterVertically,
                      ) {
                        Text(
                            text =
                                (when (hwConfiguration.unit) {
                                      "celsius" -> hwConfiguration.city?.feelsLike
                                      "fahrenheit" -> hwConfiguration.city?.feelsLikeFahrenheit
                                      else -> null
                                    })
                                    ?.let {
                                      hwFormatDecimal(it, null, 0, true, hwFormatLocale(context))
                                    } ?: "",
                            style =
                                TextStyle(
                                    color = GlanceTheme.colors.onSurface,
                                    fontSize = 12.sp,
                                    fontWeight = FontWeight.Normal,
                                ),
                        )
                        Text(
                            text =
                                when (hwConfiguration.unit) {
                                  "celsius" -> "°C"
                                  "fahrenheit" -> "°F"
                                  else -> ""
                                },
                            style =
                                TextStyle(
                                    color = GlanceTheme.colors.onSurface,
                                    fontSize = 12.sp,
                                    fontWeight = FontWeight.Normal,
                                ),
                        )
                      }
                    }
                  } else {}
                }
                Spacer(modifier = GlanceModifier.defaultWeight())
                Row(verticalAlignment = Alignment.CenterVertically) {
                  if (hwConfiguration.city?.forecast.isNullOrEmpty()) {
                    Text(
                        text =
                            context.getString(R.string.home_widget_configurable_weather_t_a7404231),
                        style =
                            TextStyle(
                                color = GlanceTheme.colors.onSurfaceVariant,
                                fontSize = 12.sp,
                                fontWeight = FontWeight.Normal,
                            ),
                    )
                  } else {
                    val hwItems = hwConfiguration.city?.forecast.orEmpty().take(4)
                    hwItems.forEachIndexed { hwIndex, hwItem ->
                      Column(
                          modifier =
                              GlanceModifier.padding(start = if (hwIndex > 0) 8.0.dp else 0.dp),
                          horizontalAlignment = Alignment.CenterHorizontally,
                      ) {
                        Text(
                            text =
                                hwItem.time?.let { hwFormatDateSkeleton(it, "j", context) } ?: "",
                            style =
                                TextStyle(
                                    color = GlanceTheme.colors.onSurfaceVariant,
                                    fontSize = 12.sp,
                                    fontWeight = FontWeight.Normal,
                                ),
                        )
                        Text(
                            modifier = GlanceModifier.padding(top = 2.0.dp),
                            text =
                                (when (hwConfiguration.unit) {
                                      "celsius" -> hwItem.temperature
                                      "fahrenheit" -> hwItem.temperatureFahrenheit
                                      else -> null
                                    })
                                    ?.let {
                                      hwFormatDecimal(it, null, 0, true, hwFormatLocale(context))
                                    } ?: "",
                            style =
                                TextStyle(
                                    color = GlanceTheme.colors.onSurface,
                                    fontSize = 16.sp,
                                    fontWeight = FontWeight.Normal,
                                ),
                        )
                      }
                    }
                  }
                }
              }
            }
            else -> {
              Column(horizontalAlignment = Alignment.Start) {
                if (hwConfiguration.label != null) {
                  Text(
                      text = (hwConfiguration.label ?: ""),
                      style =
                          TextStyle(
                              color = GlanceTheme.colors.onSurface,
                              fontSize = 18.sp,
                              fontWeight = FontWeight.Medium,
                          ),
                  )
                } else {
                  Text(
                      text = (hwConfiguration.city?.title ?: ""),
                      style =
                          TextStyle(
                              color = GlanceTheme.colors.onSurface,
                              fontSize = 18.sp,
                              fontWeight = FontWeight.Medium,
                          ),
                  )
                }
                Row(
                    modifier = GlanceModifier.padding(top = 4.0.dp),
                    verticalAlignment = Alignment.CenterVertically,
                ) {
                  Text(
                      text =
                          (when (hwConfiguration.unit) {
                                "celsius" -> hwConfiguration.city?.temperature
                                "fahrenheit" -> hwConfiguration.city?.temperatureFahrenheit
                                else -> null
                              })
                              ?.let { hwFormatDecimal(it, null, 0, true, hwFormatLocale(context)) }
                              ?: "",
                      style = TextStyle(color = GlanceTheme.colors.onSurface),
                  )
                  Text(
                      text =
                          when (hwConfiguration.unit) {
                            "celsius" -> "°C"
                            "fahrenheit" -> "°F"
                            else -> ""
                          },
                      style = TextStyle(color = GlanceTheme.colors.onSurface),
                  )
                }
                Text(
                    modifier = GlanceModifier.padding(top = 4.0.dp),
                    text = (hwConfiguration.city?.condition ?: ""),
                    style =
                        TextStyle(
                            color = GlanceTheme.colors.onSurface,
                            fontSize = 12.sp,
                            fontWeight = FontWeight.Normal,
                        ),
                )
                if (hwConfiguration.showFeelsLike == true) {
                  Row(
                      modifier = GlanceModifier.padding(top = 4.0.dp),
                      verticalAlignment = Alignment.CenterVertically,
                  ) {
                    Text(
                        text =
                            context.getString(R.string.home_widget_configurable_weather_t_c7edc19f),
                        style =
                            TextStyle(
                                color = GlanceTheme.colors.onSurfaceVariant,
                                fontSize = 12.sp,
                                fontWeight = FontWeight.Normal,
                            ),
                    )
                    Row(
                        modifier = GlanceModifier.padding(start = 4.0.dp),
                        verticalAlignment = Alignment.CenterVertically,
                    ) {
                      Text(
                          text =
                              (when (hwConfiguration.unit) {
                                    "celsius" -> hwConfiguration.city?.feelsLike
                                    "fahrenheit" -> hwConfiguration.city?.feelsLikeFahrenheit
                                    else -> null
                                  })
                                  ?.let {
                                    hwFormatDecimal(it, null, 0, true, hwFormatLocale(context))
                                  } ?: "",
                          style =
                              TextStyle(
                                  color = GlanceTheme.colors.onSurface,
                                  fontSize = 12.sp,
                                  fontWeight = FontWeight.Normal,
                              ),
                      )
                      Text(
                          text =
                              when (hwConfiguration.unit) {
                                "celsius" -> "°C"
                                "fahrenheit" -> "°F"
                                else -> ""
                              },
                          style =
                              TextStyle(
                                  color = GlanceTheme.colors.onSurface,
                                  fontSize = 12.sp,
                                  fontWeight = FontWeight.Normal,
                              ),
                      )
                    }
                  }
                } else {}
              }
            }
          }
        } else {
          Text(
              text = context.getString(R.string.home_widget_configurable_weather_t_5167d3a4),
              style = TextStyle(color = GlanceTheme.colors.onSurface),
          )
        }
      }
    }
  }
}

data class ConfigurableWeatherCityEntity(
    val id: String,
    val title: String,
    val subtitle: String? = null,
    val temperature: Double? = null,
    val temperatureFahrenheit: Double? = null,
    val feelsLike: Double? = null,
    val feelsLikeFahrenheit: Double? = null,
    val condition: String? = null,
    val forecast: List<ConfigurableWeatherCityForecastItem> = emptyList(),
) {
  companion object {
    private const val STORAGE_KEY = "home_widget.ConfigurableWeather.configuration.entities.city"

    fun all(
        prefs: android.content.SharedPreferences,
        now: Long = System.currentTimeMillis(),
    ): List<ConfigurableWeatherCityEntity> {
      val path = prefs.getString(STORAGE_KEY, null) ?: return emptyList()
      return try {
        val file = java.io.File(path)
        if (!file.exists()) return emptyList()
        val array = org.json.JSONArray(file.readText())
        List(array.length()) { index -> fromJson(array.optJSONObject(index), now) }.filterNotNull()
      } catch (_: Exception) {
        emptyList()
      }
    }

    fun resolve(
        id: String?,
        all: List<ConfigurableWeatherCityEntity>,
    ): ConfigurableWeatherCityEntity? = all.firstOrNull { it.id == id } ?: all.firstOrNull()

    fun fromJson(
        obj: org.json.JSONObject?,
        now: Long = System.currentTimeMillis(),
    ): ConfigurableWeatherCityEntity? {
      val json = obj ?: return null
      val id = json.opt("id") as? String ?: return null
      val title = json.opt("title") as? String ?: return null
      val timedValues = resolveTimedValues(json.optJSONObject("timedData"), now)
      return ConfigurableWeatherCityEntity(
          id = id,
          title = title,
          subtitle = json.opt("subtitle") as? String,
          temperature =
              if (json.has("temperature") && !json.isNull("temperature"))
                  json.optDouble("temperature")
              else null,
          temperatureFahrenheit =
              if (json.has("temperatureFahrenheit") && !json.isNull("temperatureFahrenheit"))
                  json.optDouble("temperatureFahrenheit")
              else null,
          feelsLike =
              if (json.has("feelsLike") && !json.isNull("feelsLike")) json.optDouble("feelsLike")
              else null,
          feelsLikeFahrenheit =
              if (json.has("feelsLikeFahrenheit") && !json.isNull("feelsLikeFahrenheit"))
                  json.optDouble("feelsLikeFahrenheit")
              else null,
          condition =
              if (timedValues.has("condition") && !timedValues.isNull("condition"))
                  timedValues.optString("condition")
              else "",
          forecast =
              ConfigurableWeatherCityForecastItem.fromJsonArray(json.optJSONArray("forecast"))
                  .orEmpty(),
      )
    }

    private fun resolveTimedValues(
        timedData: org.json.JSONObject?,
        now: Long,
    ): org.json.JSONObject {
      val json = timedData ?: return org.json.JSONObject()
      var activeKey: String? = null
      var activeTimestamp = 0L
      val keys = json.keys()
      while (keys.hasNext()) {
        val key = keys.next()
        val timestamp = key.toLongOrNull() ?: continue
        if (timestamp <= now && (activeKey == null || timestamp > activeTimestamp)) {
          activeKey = key
          activeTimestamp = timestamp
        }
      }
      val resolvedKey = activeKey ?: return org.json.JSONObject()
      return json.optJSONObject(resolvedKey) ?: org.json.JSONObject()
    }
  }
}

data class ConfigurableWeatherCityForecastItem(
    val time: java.util.Date? = null,
    val temperature: Double? = null,
    val temperatureFahrenheit: Double? = null,
) {
  companion object {
    fun fromPath(path: String?): List<ConfigurableWeatherCityForecastItem>? {
      if (path == null) return null
      return try {
        val file = java.io.File(path)
        if (!file.exists()) return null
        fromJsonArray(org.json.JSONArray(file.readText()))
      } catch (_: Exception) {
        null
      }
    }

    fun fromJsonArray(array: org.json.JSONArray?): List<ConfigurableWeatherCityForecastItem>? {
      if (array == null) return null
      return List(array.length()) { index -> fromJson(array.optJSONObject(index)) }
    }

    fun fromJson(obj: org.json.JSONObject?): ConfigurableWeatherCityForecastItem {
      val json = obj ?: org.json.JSONObject()
      return ConfigurableWeatherCityForecastItem(
          time =
              hwParseIsoDate(
                  if (json.has("time") && !json.isNull("time")) json.optString("time") else ""
              ),
          temperature =
              if (json.has("temperature") && !json.isNull("temperature"))
                  json.optDouble("temperature")
              else null,
          temperatureFahrenheit =
              if (json.has("temperatureFahrenheit") && !json.isNull("temperatureFahrenheit"))
                  json.optDouble("temperatureFahrenheit")
              else null,
      )
    }
  }
}

data class ConfigurableWeatherConfiguration(
    val city: ConfigurableWeatherCityEntity? = null,
    val unit: String = "celsius",
    val showFeelsLike: Boolean = false,
    val label: String? = null,
) {
  companion object {
    private const val INSTANCE_KEY_PREFIX =
        "home_widget.ConfigurableWeather.configuration.instance."

    fun instanceKey(appWidgetId: Int): String = INSTANCE_KEY_PREFIX + appWidgetId

    fun forWidget(
        prefs: android.content.SharedPreferences,
        appWidgetId: Int?,
    ): ConfigurableWeatherConfiguration {
      val stored = appWidgetId?.let { prefs.getString(instanceKey(it), null) }
      val json =
          stored?.let { runCatching { org.json.JSONObject(it) }.getOrNull() }
              ?: org.json.JSONObject()
      return ConfigurableWeatherConfiguration(
          city =
              ConfigurableWeatherCityEntity.resolve(
                  (json.opt("city") as? String),
                  ConfigurableWeatherCityEntity.all(prefs),
              ),
          unit =
              ((json.opt("unit") as? String)?.takeIf { it in setOf("celsius", "fahrenheit") }
                  ?: "celsius"),
          showFeelsLike = ((json.opt("showFeelsLike") as? Boolean) ?: false),
          label = (json.opt("label") as? String)?.takeIf { it.isNotEmpty() },
      )
    }

    fun preview(prefs: android.content.SharedPreferences): ConfigurableWeatherConfiguration {
      return ConfigurableWeatherConfiguration(
          city =
              ConfigurableWeatherCityEntity.resolve(null, ConfigurableWeatherCityEntity.all(prefs))
                  ?: ConfigurableWeatherCityEntity(
                      id = "",
                      title = "Berlin",
                      temperature = 21.0,
                      temperatureFahrenheit = 70.0,
                      feelsLike = 19.0,
                      feelsLikeFahrenheit = 66.0,
                      condition = "Sunny",
                      forecast =
                          listOf(
                              ConfigurableWeatherCityForecastItem(
                                  time = hwParseIsoDate("2026-09-21T13:00:00Z"),
                                  temperature = 22.0,
                                  temperatureFahrenheit = 72.0,
                              ),
                              ConfigurableWeatherCityForecastItem(
                                  time = hwParseIsoDate("2026-09-21T14:00:00Z"),
                                  temperature = 23.0,
                                  temperatureFahrenheit = 73.0,
                              ),
                              ConfigurableWeatherCityForecastItem(
                                  time = hwParseIsoDate("2026-09-21T15:00:00Z"),
                                  temperature = 21.0,
                                  temperatureFahrenheit = 70.0,
                              ),
                              ConfigurableWeatherCityForecastItem(
                                  time = hwParseIsoDate("2026-09-21T16:00:00Z"),
                                  temperature = 19.0,
                                  temperatureFahrenheit = 66.0,
                              ),
                          ),
                  ),
          unit = "celsius",
          showFeelsLike = false,
          label = null,
      )
    }
  }
}

private fun hwCurrentLocales(context: Context): List<String> {
  val configured = ConfigurationCompat.getLocales(context.resources.configuration)
  val tags = mutableListOf<String>()
  for (index in 0 until configured.size()) {
    val locale = configured[index] ?: continue
    val tag = locale.toLanguageTag()
    if (tag.isNotEmpty() && tag != "und") tags.add(tag)
  }
  if (tags.isEmpty()) {
    val fallback = Locale.getDefault().toLanguageTag()
    if (fallback.isNotEmpty() && fallback != "und") tags.add(fallback)
  }
  return tags
}

private fun hwFormatLocale(context: Context): Locale =
    ConfigurationCompat.getLocales(context.resources.configuration)[0] ?: Locale.getDefault()

private fun hwFormatDecimal(
    value: Number,
    minFraction: Int?,
    maxFraction: Int?,
    grouping: Boolean,
    locale: Locale,
): String {
  val formatter = NumberFormat.getNumberInstance(locale)
  formatter.isGroupingUsed = grouping
  minFraction?.let { formatter.minimumFractionDigits = it }
  maxFraction?.let { formatter.maximumFractionDigits = it }
  return formatter.format(value)
}

private fun hwParseIsoDate(value: String): Date? {
  fun normalize(raw: String): String {
    var body = raw.trim()
    var zone = "+0000"
    if (body.endsWith("Z", ignoreCase = true)) {
      body = body.substring(0, body.length - 1)
    } else {
      val sign = maxOf(body.lastIndexOf('+'), body.lastIndexOf('-'))
      if (sign > 18) {
        zone = body.substring(sign).replace(":", "")
        body = body.substring(0, sign)
      }
    }
    if (zone.length == 3) zone += "00"
    var fraction = ""
    val dot = body.indexOf('.')
    if (dot >= 0) {
      fraction = body.substring(dot + 1).filter { it.isDigit() }
      body = body.substring(0, dot)
    }
    return body + "." + (fraction + "000").substring(0, 3) + zone
  }

  val formatter = SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ss.SSSZ", Locale.US)
  formatter.timeZone = TimeZone.getTimeZone("UTC")
  formatter.isLenient = false
  return try {
    formatter.parse(normalize(value))
  } catch (_: Exception) {
    null
  }
}

private fun hwResolveTimeZone(id: String?): TimeZone {
  if (id.isNullOrEmpty()) return TimeZone.getDefault()
  val normalized = id.replace(Regex("^(UTC|UT)(?=[+-])"), "GMT")
  val zone = TimeZone.getTimeZone(normalized)
  val unknown = zone.id == "GMT" && !normalized.equals("GMT", ignoreCase = true)
  return if (unknown) TimeZone.getDefault() else zone
}

private fun hwFormatDateSkeleton(
    date: Date,
    skeleton: String,
    context: Context,
    timeZoneId: String? = null,
): String {
  val locale = hwFormatLocale(context)
  val hour = if (AndroidDateFormat.is24HourFormat(context)) 'H' else 'h'
  val pattern = AndroidDateFormat.getBestDateTimePattern(locale, skeleton.replace('j', hour))
  val formatter = SimpleDateFormat(pattern, locale)
  formatter.timeZone = hwResolveTimeZone(timeZoneId)
  return formatter.format(date)
}
