/// The native functions a generated widget calls to read, resolve, format and
/// render its values.
///
/// Each helper is a self-contained pair of Swift and Kotlin function bodies
/// plus the helpers it calls. A widget's tree names the ones it needs
/// ([HWWidget.nativeHelpers]); `home_widget_cli` resolves that to a
/// dependency-ordered list and emits each body once per generated file.
///
/// Formatting runs at render time, in the device's locale including its region
/// — iOS `Locale.current`, Android `context.resources.configuration.locales[0]`
/// — not in the locale list the compiled translations resolve against. Dates
/// render in the device's zone unless a call passes an IANA id; an empty or
/// unknown id falls back to the device zone rather than to UTC, and an unusable
/// currency code degrades to plain decimals, so data-bound ids and codes can
/// never crash a widget or silently shift a time.
library;

import 'widgets/hw_generatable.dart';

/// A native function emitted into generated widget sources.
///
/// The Swift body goes to file scope in the generated Widget.swift, the Kotlin
/// one to a private top-level function in the generated `<Name>HomeWidget.kt`.
/// Both come out of [toSwift] / [toKotlin], which ignore their arguments: a
/// helper is the same source wherever it lands. The bodies use short type
/// names and name what that costs in [kotlinImports] / [swiftImports], which
/// the generator merges into the file's import block alongside the widgets'
/// own.
///
/// A helper only one platform reaches for declares no body for the other; a
/// helper without a body for a platform is emitted nowhere on it, contributes
/// none of its imports there and is dropped from that platform's dependency
/// closure.
enum HWNativeHelper implements HWGeneratable {
  /// The locale every formatter runs in: the device's own, region included.
  ///
  /// Swift reaches `Locale` globally; the Kotlin call sites pass
  /// `hwFormatLocale(context)`, or the context itself to a helper that needs
  /// more of it, because the configuration is only reachable through the
  /// composable's context.
  hwFormatLocale(
    swift: '''
func hwFormatLocale() -> Locale {
  return Locale.current
}''',
    kotlin: '''
private fun hwFormatLocale(context: Context): Locale =
    ConfigurationCompat.getLocales(context.resources.configuration)[0]
        ?: Locale.getDefault()''',
    kotlinImports: {
      'import android.content.Context',
      'import androidx.core.os.ConfigurationCompat',
      'import java.util.Locale',
    },
  ),

  /// The zone a date is displayed in, from an optional IANA id.
  ///
  /// A null, empty or unknown id is the device's own zone, so a data-bound id
  /// the device does not know shows local time rather than jumping to UTC.
  hwResolveTimeZone(
    swift: r'''
func hwResolveTimeZone(_ id: String?) -> TimeZone {
  return id.flatMap { $0.isEmpty ? nil : TimeZone(identifier: $0) } ?? TimeZone.current
}''',
    kotlin: '''
private fun hwResolveTimeZone(id: String?): TimeZone {
    if (id.isNullOrEmpty()) return TimeZone.getDefault()
    val normalized = id.replace(Regex("^(UTC|UT)(?=[+-])"), "GMT")
    val zone = TimeZone.getTimeZone(normalized)
    val unknown = zone.id == "GMT" && !normalized.equals("GMT", ignoreCase = true)
    return if (unknown) TimeZone.getDefault() else zone
}''',
    kotlinImports: {'import java.util.TimeZone'},
    localeDependent: false,
  ),

  /// A payload value as the text a URL carries it as, or null for a value
  /// that is not there.
  ///
  /// The generated Dart reads exactly these spellings back: a number as Dart
  /// prints it, `true` or `false`, and a date as its milliseconds since the
  /// epoch.
  hwPayloadValue(
    swift: r'''
func hwPayloadValue(_ value: String?) -> String? {
  return value
}

func hwPayloadValue(_ value: Int?) -> String? {
  return value.map { String($0) }
}

func hwPayloadValue(_ value: Double?) -> String? {
  return value.map {
    $0.isNaN ? "NaN" : $0.isInfinite ? ($0 < 0 ? "-Infinity" : "Infinity") : String($0)
  }
}

func hwPayloadValue(_ value: Bool?) -> String? {
  return value.map { $0 ? "true" : "false" }
}

func hwPayloadValue(_ value: Date?) -> String? {
  return value.map { String(Int64(($0.timeIntervalSince1970 * 1000).rounded())) }
}''',
    kotlin: '''
private fun hwPayloadValue(value: Any?): String? =
    when (value) {
        null -> null
        is Date -> value.time.toString()
        else -> value.toString()
    }''',
    kotlinImports: {'import java.util.Date'},
    localeDependent: false,
  ),

  /// The URL a tap opens: `head` with every payload value that is there
  /// appended as a percent-encoded query parameter, then `marker` and
  /// `fragment`.
  ///
  /// Every character outside the unreserved set is encoded, a space as `%20`
  /// and a `+` as `%2B`, which is what Dart's `Uri.queryParameters` decodes.
  hwPayloadUrl(
    swift: r'''
func hwPayloadUrl(
  _ head: String, _ payload: [(String, String?)], _ marker: String, _ fragment: String
) -> URL? {
  let unreserved = CharacterSet(
    charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")
  var url = head
  var separator = head.contains("?") ? "&" : "?"
  for (name, value) in payload {
    guard let value = value,
      let encoded = value.addingPercentEncoding(withAllowedCharacters: unreserved)
    else { continue }
    url += separator + name + "=" + encoded
    separator = "&"
  }
  if !marker.isEmpty {
    url += separator + marker
  }
  return URL(string: url + fragment)
}''',
    kotlin: '''
private fun hwPayloadUrl(
    head: String,
    payload: List<Pair<String, String?>>,
    marker: String,
    fragment: String,
): Uri {
    val url = StringBuilder(head)
    var separator = if (head.contains('?')) '&' else '?'
    for ((name, value) in payload) {
        if (value == null) continue
        url.append(separator).append(name).append('=').append(Uri.encode(value))
        separator = '&'
    }
    if (marker.isNotEmpty()) url.append(separator).append(marker)
    return Uri.parse(url.append(fragment).toString())
}''',
    kotlinImports: {'import android.net.Uri'},
    localeDependent: false,
  ),

  /// A region of the widget whose tap opens the app with `url`, or the bare
  /// content when there is no URL to open.
  ///
  /// The plain button style keeps the content in its own colors.
  hwLink(
    swift: '''
func hwLink<Content: View>(_ url: URL?, @ViewBuilder content: () -> Content) -> some View {
  return Group {
    if let url = url {
      Link(destination: url, label: content)
        .buttonStyle(.plain)
    } else {
      content()
    }
  }
}''',
    swiftImports: {'import SwiftUI'},
    localeDependent: false,
  ),

  /// Parses the ISO 8601 string a date field is stored as.
  ///
  /// The generated Dart writes `toUtc().toIso8601String()` — six fractional
  /// digits and `Z` — but hand-written or older payloads may carry no fraction,
  /// any number of fractional digits, or a `±hh:mm`, `±hhmm` or `±hh` offset.
  /// Both platforms normalize the fraction to the three digits their parser
  /// accepts, and treat a missing zone as UTC. Unparseable input is null, never
  /// a throw at render time. [isNativeIsoDate] mirrors what is read.
  hwParseIsoDate(
    swift: r'''
func hwParseIsoDate(_ value: String) -> Date? {
  func normalize(_ raw: String) -> String {
    var body = raw.trimmingCharacters(in: .whitespaces)
    var zone = "Z"
    if let last = body.last, last == "Z" || last == "z" {
      body.removeLast()
    } else if let sign = body.lastIndex(where: { $0 == "+" || $0 == "-" }),
      body.distance(from: body.startIndex, to: sign) > 18
    {
      zone = String(body[sign...])
      body = String(body[body.startIndex..<sign])
    }
    var fraction = ""
    if let dot = body.firstIndex(of: ".") {
      fraction = String(body[body.index(after: dot)...]).filter { $0.isNumber }
      body = String(body[body.startIndex..<dot])
    }
    return body + "." + String((fraction + "000").prefix(3)) + zone
  }

  let formatter = ISO8601DateFormatter()
  formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
  return formatter.date(from: normalize(value))
}''',
    kotlin: '''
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
}''',
    kotlinImports: {
      'import java.text.SimpleDateFormat',
      'import java.util.Date',
      'import java.util.Locale',
      'import java.util.TimeZone',
    },
    localeDependent: false,
  ),

  /// Renders a plain decimal number, e.g. `1,234.5`.
  ///
  /// Null fraction bounds leave the locale's own defaults in place, which is at
  /// most three fraction digits — the same as `intl`'s `decimalPattern`.
  hwFormatDecimal(
    swift: '''
func hwFormatDecimal(
  _ value: NSNumber, minFraction: Int?, maxFraction: Int?, grouping: Bool
) -> String {
  let formatter = NumberFormatter()
  formatter.locale = hwFormatLocale()
  formatter.numberStyle = .decimal
  formatter.usesGroupingSeparator = grouping
  if let minFraction { formatter.minimumFractionDigits = minFraction }
  if let maxFraction { formatter.maximumFractionDigits = maxFraction }
  return formatter.string(from: value) ?? value.stringValue
}''',
    kotlin: '''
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
}''',
    kotlinImports: {
      'import java.text.NumberFormat',
      'import java.util.Locale',
    },
    dependencies: [HWNativeHelper.hwFormatLocale],
  ),

  /// Renders a fraction as a percentage: `0.5` becomes `50%`.
  hwFormatPercent(
    swift: '''
func hwFormatPercent(_ value: NSNumber, minFraction: Int?, maxFraction: Int?) -> String {
  let formatter = NumberFormatter()
  formatter.locale = hwFormatLocale()
  formatter.numberStyle = .percent
  if let minFraction { formatter.minimumFractionDigits = minFraction }
  if let maxFraction { formatter.maximumFractionDigits = maxFraction }
  return formatter.string(from: value) ?? value.stringValue
}''',
    kotlin: '''
private fun hwFormatPercent(
    value: Number,
    minFraction: Int?,
    maxFraction: Int?,
    locale: Locale,
): String {
    val formatter = NumberFormat.getPercentInstance(locale)
    minFraction?.let { formatter.minimumFractionDigits = it }
    maxFraction?.let { formatter.maximumFractionDigits = it }
    return formatter.format(value)
}''',
    kotlinImports: {
      'import java.text.NumberFormat',
      'import java.util.Locale',
    },
    dependencies: [HWNativeHelper.hwFormatLocale],
  ),

  /// Renders an amount of money in the ISO 4217 currency `code`.
  ///
  /// The code can come from widget data, so an empty or unknown one falls back
  /// to plain decimals instead of throwing. Swift checks it against the
  /// system's currency list on iOS 16 and up — `Locale.isoCurrencyCodes` is
  /// deprecated there, and generated code must build without warnings — and
  /// against its shape on iOS 15.
  ///
  /// `NumberFormatter` re-derives its fraction digits from `currencyCode`, but
  /// `DecimalFormat.setCurrency` leaves the locale's own in place, so the Kotlin
  /// side applies the currency's `defaultFractionDigits` itself — otherwise a
  /// zero-digit currency like JPY renders as `¥1,234.50` on Android alone. A
  /// negative default is what pseudo-currencies such as XXX report; those keep
  /// the formatter's own digits.
  hwFormatCurrency(
    swift: r'''
func hwFormatCurrency(_ value: NSNumber, code: String, decimals: Int?) -> String {
  let formatter = NumberFormatter()
  formatter.locale = hwFormatLocale()
  let isoCode = code.uppercased()
  let isCode: Bool
  if #available(iOS 16.0, macOS 13.0, tvOS 16.0, watchOS 9.0, *) {
    isCode = Locale.Currency.isoCurrencies.contains { $0.identifier.uppercased() == isoCode }
  } else {
    isCode = isoCode.count == 3 && isoCode.allSatisfy { $0.isLetter }
  }
  formatter.numberStyle = isCode ? .currency : .decimal
  if isCode { formatter.currencyCode = isoCode }
  if let decimals {
    formatter.minimumFractionDigits = decimals
    formatter.maximumFractionDigits = decimals
  }
  return formatter.string(from: value) ?? value.stringValue
}''',
    kotlin: '''
private fun hwFormatCurrency(
    value: Number,
    code: String,
    decimals: Int?,
    locale: Locale,
): String {
    val resolved =
        try {
            Currency.getInstance(code.uppercase(Locale.ROOT))
        } catch (_: IllegalArgumentException) {
            null
        }
    val formatter =
        if (resolved == null) {
            NumberFormat.getNumberInstance(locale)
        } else {
            NumberFormat.getCurrencyInstance(locale).apply {
                currency = resolved
                val defaults = resolved.defaultFractionDigits
                if (defaults >= 0) {
                    minimumFractionDigits = defaults
                    maximumFractionDigits = defaults
                }
            }
        }
    decimals?.let {
        formatter.minimumFractionDigits = it
        formatter.maximumFractionDigits = it
    }
    return formatter.format(value)
}''',
    kotlinImports: {
      'import java.text.NumberFormat',
      'import java.util.Currency',
      'import java.util.Locale',
    },
    dependencies: [HWNativeHelper.hwFormatLocale],
  ),

  /// Renders a large number in short form: `1200` becomes `1.2K`.
  ///
  /// Both platforms gained a compact formatter one version after the oldest one
  /// generated widgets run on — iOS 15, Android API 24 — so below that the value
  /// renders as a plain decimal rather than not at all.
  hwFormatCompact(
    swift: '''
func hwFormatCompact(_ value: NSNumber) -> String {
  if #available(iOS 15.0, macOS 12.0, tvOS 15.0, watchOS 8.0, *) {
    return value.doubleValue.formatted(.number.notation(.compactName).locale(hwFormatLocale()))
  }
  let formatter = NumberFormatter()
  formatter.locale = hwFormatLocale()
  formatter.numberStyle = .decimal
  return formatter.string(from: value) ?? value.stringValue
}''',
    kotlin: '''
private fun hwFormatCompact(value: Number, locale: Locale): String {
    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
        val compact =
            CompactDecimalFormat.getInstance(
                locale,
                CompactDecimalFormat.CompactStyle.SHORT,
            )
        return compact.format(value)
    }
    return NumberFormat.getNumberInstance(locale).format(value)
}''',
    kotlinImports: {
      'import android.icu.text.CompactDecimalFormat',
      'import android.os.Build',
      'import java.text.NumberFormat',
      'import java.util.Locale',
    },
    dependencies: [HWNativeHelper.hwFormatLocale],
  ),

  /// Renders a number with an explicit ICU `DecimalFormat` pattern such as
  /// `#,##0.00`, in the locale's own digits and separators.
  ///
  /// `NumberFormatter` has no pattern property that covers negatives, so the
  /// Swift side splits the ICU sub-patterns itself. `DecimalFormat` rejects a
  /// malformed pattern outright, so the Kotlin side falls back to the locale's
  /// own decimal format rather than letting the whole widget fail to load.
  hwFormatNumberPattern(
    swift: '''
func hwFormatNumberPattern(_ value: NSNumber, _ pattern: String) -> String {
  let formatter = NumberFormatter()
  formatter.locale = hwFormatLocale()
  let parts = pattern.components(separatedBy: ";")
  let positive = parts.first ?? pattern
  formatter.positiveFormat = positive
  formatter.negativeFormat = parts.count > 1 ? parts[1] : "-" + positive
  return formatter.string(from: value) ?? value.stringValue
}''',
    kotlin: '''
private fun hwFormatNumberPattern(
    value: Number,
    pattern: String,
    locale: Locale,
): String {
    val formatter =
        try {
            DecimalFormat(pattern, DecimalFormatSymbols.getInstance(locale))
        } catch (_: IllegalArgumentException) {
            NumberFormat.getNumberInstance(locale)
        }
    return formatter.format(value)
}''',
    kotlinImports: {
      'import java.text.DecimalFormat',
      'import java.text.DecimalFormatSymbols',
      'import java.text.NumberFormat',
      'import java.util.Locale',
    },
    dependencies: [HWNativeHelper.hwFormatLocale],
  ),

  /// Renders a date from an ICU skeleton such as `yMMMd`, whose field ordering
  /// and separators the locale decides.
  ///
  /// Android's skeleton resolver is `android.text.format.DateFormat`, which
  /// shares its short name with the `java.text.DateFormat` the styled helper
  /// needs, so this one imports it under an alias. It resolves `j` from the
  /// locale alone, so the Kotlin side takes the context and turns `j` into `H`
  /// or `h` first, whichever the system's 24-hour setting asks for; iOS follows
  /// that setting through `Locale.current`.
  hwFormatDateSkeleton(
    swift: '''
func hwFormatDateSkeleton(_ date: Date, _ skeleton: String, timeZone: String? = nil) -> String {
  let locale = hwFormatLocale()
  let formatter = DateFormatter()
  formatter.locale = locale
  formatter.timeZone = hwResolveTimeZone(timeZone)
  formatter.dateFormat =
    DateFormatter.dateFormat(fromTemplate: skeleton, options: 0, locale: locale) ?? skeleton
  return formatter.string(from: date)
}''',
    kotlin: '''
private fun hwFormatDateSkeleton(
    date: Date,
    skeleton: String,
    context: Context,
    timeZoneId: String? = null,
): String {
    val locale = hwFormatLocale(context)
    val hour = if (AndroidDateFormat.is24HourFormat(context)) 'H' else 'h'
    val pattern =
        AndroidDateFormat.getBestDateTimePattern(locale, skeleton.replace('j', hour))
    val formatter = SimpleDateFormat(pattern, locale)
    formatter.timeZone = hwResolveTimeZone(timeZoneId)
    return formatter.format(date)
}''',
    kotlinImports: {
      'import android.content.Context',
      'import android.text.format.DateFormat as AndroidDateFormat',
      'import java.text.SimpleDateFormat',
      'import java.util.Date',
    },
    dependencies: [
      HWNativeHelper.hwFormatLocale,
      HWNativeHelper.hwResolveTimeZone,
    ],
    hourCycleDependent: true,
  ),

  /// Renders a date with an explicit ICU pattern such as `dd.MM.yyyy HH:mm`,
  /// which comes out the same way in every locale.
  ///
  /// `SimpleDateFormat` rejects a malformed pattern outright, so the Kotlin side
  /// falls back to the locale's default date and time rather than letting the
  /// whole widget fail to load.
  hwFormatDatePattern(
    swift: '''
func hwFormatDatePattern(_ date: Date, _ pattern: String, timeZone: String? = nil) -> String {
  let formatter = DateFormatter()
  formatter.locale = hwFormatLocale()
  formatter.timeZone = hwResolveTimeZone(timeZone)
  formatter.dateFormat = pattern
  return formatter.string(from: date)
}''',
    kotlin: '''
private fun hwFormatDatePattern(
    date: Date,
    pattern: String,
    locale: Locale,
    timeZoneId: String? = null,
): String {
    val formatter =
        try {
            SimpleDateFormat(pattern, locale)
        } catch (_: IllegalArgumentException) {
            DateFormat.getDateTimeInstance(
                DateFormat.MEDIUM,
                DateFormat.SHORT,
                locale,
            )
        }
    formatter.timeZone = hwResolveTimeZone(timeZoneId)
    return formatter.format(date)
}''',
    kotlinImports: {
      'import java.text.DateFormat',
      'import java.text.SimpleDateFormat',
      'import java.util.Date',
      'import java.util.Locale',
    },
    dependencies: [
      HWNativeHelper.hwFormatLocale,
      HWNativeHelper.hwResolveTimeZone,
    ],
  ),

  /// Renders a date from a pair of length presets, either of which may be
  /// absent to leave that part out.
  ///
  /// Swift takes `DateFormatter.Style` (`.none` for an absent part), Kotlin the
  /// `java.text.DateFormat` constants with null for absent — no custom enum on
  /// either side.
  hwFormatDateStyled(
    swift: '''
func hwFormatDateStyled(
  _ date: Date,
  dateStyle: DateFormatter.Style,
  timeStyle: DateFormatter.Style,
  timeZone: String? = nil
) -> String {
  let formatter = DateFormatter()
  formatter.locale = hwFormatLocale()
  formatter.timeZone = hwResolveTimeZone(timeZone)
  formatter.dateStyle = dateStyle
  formatter.timeStyle = timeStyle
  return formatter.string(from: date)
}''',
    kotlin: '''
private fun hwFormatDateStyled(
    date: Date,
    dateStyle: Int?,
    timeStyle: Int?,
    locale: Locale,
    timeZoneId: String? = null,
): String {
    val formatter =
        when {
            dateStyle != null && timeStyle != null ->
                DateFormat.getDateTimeInstance(dateStyle, timeStyle, locale)
            dateStyle != null -> DateFormat.getDateInstance(dateStyle, locale)
            timeStyle != null -> DateFormat.getTimeInstance(timeStyle, locale)
            else ->
                DateFormat.getDateTimeInstance(
                    DateFormat.MEDIUM,
                    DateFormat.SHORT,
                    locale,
                )
        }
    formatter.timeZone = hwResolveTimeZone(timeZoneId)
    return formatter.format(date)
}''',
    kotlinImports: {
      'import java.text.DateFormat',
      'import java.util.Date',
      'import java.util.Locale',
    },
    dependencies: [
      HWNativeHelper.hwFormatLocale,
      HWNativeHelper.hwResolveTimeZone,
    ],
    hourCycleDependent: true,
  ),

  /// The user's preferred languages, most-wanted first, as BCP 47 tags.
  ///
  /// Android reads the tags through `toLanguageTag()` rather than
  /// `getLanguage()`, which still returns the obsolete ISO 639 codes (iw, in,
  /// ji) and drops the script subtag — a `zh-Hant` device would arrive as
  /// plain `zh` and lose against a `zh-Hans` translation. Swift needs no
  /// context threaded in, as `Locale` is globally reachable.
  hwCurrentLocales(
    swift: r'''
func hwCurrentLocales() -> [String] {
  let preferred = Locale.preferredLanguages.map {
    $0.replacingOccurrences(of: "_", with: "-")
  }
  if preferred.isEmpty {
    return [Locale.current.identifier.replacingOccurrences(of: "_", with: "-")]
  }
  return preferred
}''',
    kotlin: '''
private fun hwCurrentLocales(context: Context): List<String> {
    val configured = ConfigurationCompat
        .getLocales(context.resources.configuration)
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
}''',
    kotlinImports: {
      'import android.content.Context',
      'import androidx.core.os.ConfigurationCompat',
      'import java.util.Locale',
    },
  ),

  /// Picks the translation for the first of `locales` that matches, or the one
  /// under `baseLocale`, and null when even that is missing.
  ///
  /// Every entry of the list is tried by progressive truncation first
  /// (`zh-Hant-TW` → `zh-Hant` → `zh`), then against any key sharing its
  /// language with a different region or script (`pt-PT` → `pt-BR`, the
  /// lexicographically smallest key winning so the choice is deterministic).
  ///
  /// Both parts of that order are load-bearing. Truncation before siblings
  /// keeps a `zh-Hant-TW` device on `zh-Hant` instead of whichever of
  /// `zh-Hans`/`zh-Hant` sorts first. The sibling tier keeps compiled
  /// translations on the same text the OS already picks for platform
  /// resources, which get Android's parent-locale matching for free; without
  /// it a `pt-PT` device would render constants in Portuguese and keyed
  /// strings in the default locale.
  ///
  /// The locale list is a parameter on both platforms: a render site that
  /// resolves several strings reads it once rather than per string.
  hwResolveLocalized(
    swift: r'''
func hwResolveLocalized(
  _ locales: [String],
  _ values: [String: String],
  baseLocale: String
) -> String? {
  for tag in locales {
    // Progressive truncation: zh-Hant-TW -> zh-Hant -> zh.
    var candidate = tag.replacingOccurrences(of: "_", with: "-")
    while true {
      if let match = values[candidate] { return match }
      guard let cut = candidate.lastIndex(of: "-"), cut != candidate.startIndex
      else { break }
      candidate = String(candidate[candidate.startIndex..<cut])
    }
    let language = candidate
    // Same language, different region or script (pt-PT -> pt-BR).
    let siblings = values.keys.filter {
      $0.split(separator: "-").first.map(String.init) == language
    }
    if let sibling = siblings.min(), let match = values[sibling] {
      return match
    }
  }
  return values[baseLocale]
}''',
    kotlin: '''
private fun hwResolveLocalized(
    locales: List<String>,
    values: Map<String, String>,
    baseLocale: String,
): String? {
    for (locale in locales) {
        // Progressive truncation: zh-Hant-TW -> zh-Hant -> zh.
        var candidate = locale.replace('_', '-')
        while (true) {
            values[candidate]?.let { return it }
            val cut = candidate.lastIndexOf('-')
            if (cut <= 0) break
            candidate = candidate.substring(0, cut)
        }
        val language = candidate
        // Same language, different region or script (pt-PT -> pt-BR).
        var sibling: String? = null
        for (key in values.keys) {
            if (key.substringBefore('-') != language) continue
            val current = sibling
            if (current == null || key < current) sibling = key
        }
        if (sibling != null) {
            values[sibling]?.let { return it }
        }
    }
    return values[baseLocale]
}''',
  ),

  /// The string entries of a decoded JSON object, skipping anything that is not
  /// text.
  ///
  /// The stored shape of a localized string is one JSON object of locale tag to
  /// text, so a value of another type is a payload the app wrote wrong; it is
  /// dropped rather than rendered or thrown over.
  hwLocalizedEntries(
    swift: '''
func hwLocalizedEntries(_ json: [String: Any]) -> [String: String] {
  var values: [String: String] = [:]
  for (name, value) in json {
    if let text = value as? String { values[name] = text }
  }
  return values
}''',
    kotlin: '''
private fun hwLocalizedEntries(json: JSONObject): Map<String, String> {
    val parsed = mutableMapOf<String, String>()
    val keys = json.keys()
    while (keys.hasNext()) {
        val name = keys.next()
        val value = json.opt(name)
        if (value is String) parsed[name] = value
    }
    return parsed
}''',
    kotlinImports: {'import org.json.JSONObject'},
    localeDependent: false,
  ),

  /// [hwResolveLocalized] for a render site, where a missing translation is
  /// empty text rather than a null the layout would have to branch on.
  hwLocalize(
    swift: '''
func hwLocalize(_ values: [String: String], baseLocale: String) -> String {
  return hwResolveLocalized(hwCurrentLocales(), values, baseLocale: baseLocale) ?? ""
}''',
    kotlin: '''
private fun hwLocalize(
    locales: List<String>,
    values: Map<String, String>,
    baseLocale: String,
): String = hwResolveLocalized(locales, values, baseLocale) ?: ""''',
    dependencies: [
      HWNativeHelper.hwCurrentLocales,
      HWNativeHelper.hwResolveLocalized,
    ],
  ),

  /// Decodes a stored locale map, or null when there is nothing usable.
  ///
  /// Unreadable input — absent, malformed, not an object — leaves the compiled
  /// translations untouched rather than throwing at render time.
  hwDecodeLocalized(
    swift: '''
func hwDecodeLocalized(_ raw: String?) -> [String: String]? {
  guard let raw, let data = raw.data(using: .utf8) else { return nil }
  guard let object = try? JSONSerialization.jsonObject(with: data),
        let json = object as? [String: Any] else { return nil }
  return hwLocalizedEntries(json)
}''',
    kotlin: '''
private fun hwDecodeLocalized(raw: String?): Map<String, String>? {
    if (raw == null) return null
    return try {
        hwLocalizedEntries(JSONObject(raw))
    } catch (_: Exception) {
        null
    }
}''',
    kotlinImports: {'import org.json.JSONObject'},
    dependencies: [HWNativeHelper.hwLocalizedEntries],
    localeDependent: false,
  ),

  /// Resolves a localized string stored under a preferences key.
  ///
  /// The stored value is a single JSON object of locale tag to text, written by
  /// the generated Dart `saveData`. It is laid over the compiled translations
  /// one locale at a time and only the combined map is resolved — the same
  /// merge the generated Dart `getData` performs, so an app read and a widget
  /// render never disagree.
  hwReadLocalized(
    swift: '''
func hwReadLocalized(
  _ defaults: UserDefaults?,
  _ key: String,
  _ values: [String: String],
  baseLocale: String
) -> String {
  var merged = values
  if let stored = hwDecodeLocalized(defaults?.string(forKey: key)) {
    merged.merge(stored) { _, new in new }
  }
  return hwLocalize(merged, baseLocale: baseLocale)
}''',
    kotlin: '''
private fun hwReadLocalized(
    prefs: SharedPreferences,
    key: String,
    locales: List<String>,
    values: Map<String, String>,
    baseLocale: String,
): String {
    val merged = values.toMutableMap()
    hwDecodeLocalized(prefs.getString(key, null))?.let { merged.putAll(it) }
    return hwLocalize(locales, merged, baseLocale)
}''',
    kotlinImports: {'import android.content.SharedPreferences'},
    dependencies: [
      HWNativeHelper.hwDecodeLocalized,
      HWNativeHelper.hwLocalize,
    ],
  ),

  /// [hwReadLocalized] with the stored locale map taken from the timed entry
  /// active at render time instead of from a preferences key.
  ///
  /// The two must keep resolving alike: making a value time-based may change
  /// when it changes, never which translation a device sees.
  hwReadTimedLocalized(
    swift: '''
func hwReadTimedLocalized(
  _ timedValues: [String: Any],
  _ key: String,
  _ values: [String: String],
  baseLocale: String
) -> String {
  var merged = values
  if let stored = timedValues[key] as? [String: Any] {
    merged.merge(hwLocalizedEntries(stored)) { _, new in new }
  }
  return hwLocalize(merged, baseLocale: baseLocale)
}''',
    kotlin: '''
private fun hwReadTimedLocalized(
    timedValues: JSONObject,
    key: String,
    locales: List<String>,
    values: Map<String, String>,
    baseLocale: String,
): String {
    val merged = values.toMutableMap()
    timedValues.optJSONObject(key)?.let { merged.putAll(hwLocalizedEntries(it)) }
    return hwLocalize(locales, merged, baseLocale)
}''',
    kotlinImports: {'import org.json.JSONObject'},
    dependencies: [
      HWNativeHelper.hwLocalizedEntries,
      HWNativeHelper.hwLocalize,
    ],
  ),

  /// The longest side, in pixels, an image of [source] pixels is scaled down
  /// to before WidgetKit gets it.
  ///
  /// That is the size covering its declared box, bounded by the pixels one
  /// image may have in this widget family. WidgetKit rejects the whole widget,
  /// not just the image, once a single image has more than 4.4 times the pixels
  /// of the widget itself (measured on iOS 26.2). The view only knows the
  /// family of its widget, not the size, so each family gets a fixed area in
  /// square points: at least 15 % below what its smallest known canvas allows
  /// (133 pt square for the small family), and at least 1.6 times the area of
  /// its largest one, so a photo filling the widget stays sharp.
  ///
  /// Android has no counterpart: [hwDecodeImage] bounds a bitmap by the screen
  /// there.
  hwBoundedImageSide(
    swift: r'''
func hwBoundedImageSide(
  _ source: CGSize, _ widthPt: Double?, _ heightPt: Double?, _ family: WidgetFamily,
  _ scale: CGFloat
) -> CGFloat {
  var maxArea: CGFloat
  switch family {
  case .systemSmall: maxArea = 60_000
  case .systemMedium: maxArea = 150_000
  default: maxArea = 240_000
  }
  if #available(iOS 15.0, *), family == .systemExtraLarge { maxArea = 480_000 }
  if #available(iOS 16.0, *) {
    if family == .accessoryRectangular { maxArea = 30_000 }
    if family == .accessoryCircular || family == .accessoryInline { maxArea = 12_000 }
  }
  let aspect = source.width > 0 && source.height > 0 ? source.width / source.height : 1
  let maxSide = scale * (maxArea * max(aspect, 1 / aspect)).squareRoot()
  let widths = [widthPt.map { CGFloat($0) }, heightPt.map { CGFloat($0) * aspect }]
  guard let width = widths.compactMap({ $0 }).max() else { return maxSide }
  return min((max(width, width / aspect) * scale).rounded(), maxSide)
}''',
    swiftImports: {'import WidgetKit'},
    localeDependent: false,
  ),

  /// Decodes an image for display, from a saved file or from a Flutter asset.
  ///
  /// An absolute path is a file the app saved; anything else is a Flutter asset
  /// key, which is both how a bundled image renders and how a gallery preview
  /// stands in for an image the app has not saved yet. On iOS the widget
  /// extension is installed at `Runner.app/PlugIns/<name>.appex`, so the
  /// containing app bundle — and with it `flutter_assets` — is two levels up
  /// from the extension's own bundle; on Android the assets ship inside the APK
  /// under `assets/flutter_assets/`.
  ///
  /// Both platforms cap how much memory a widget may use while rendering, so a
  /// full-resolution photo is downsampled rather than decoded whole. The target
  /// is the image's declared size in pixels. An axis the widget declares no
  /// size for follows the source's aspect ratio. With neither axis declared,
  /// Android falls back to the screen's shorter side, which no widget exceeds.
  /// On iOS [hwBoundedImageSide] sets the bound, declared size or not. ImageIO
  /// scales to the exact bound, `BitmapFactory` to a power-of-two step.
  ///
  /// A missing file, an unreadable one or a key naming no asset is null, never
  /// a throw at render time.
  ///
  /// On Android a decoded bitmap is handed out again while anything still
  /// holds it — every size of a responsive widget, both variants of a
  /// light/dark layout, the next update — keyed by the file's path,
  /// modification time and length and the size asked for. A `RemoteViews`
  /// counts one bitmap once towards the memory a widget may use, however often
  /// it is shown.
  hwDecodeImage(
    swift: r'''
func hwDecodeImage(
  _ path: String, _ widthPt: Double?, _ heightPt: Double?, _ family: WidgetFamily
) -> UIImage? {
  func assetFile(_ asset: String) -> String? {
    let appBundleURL = Bundle.main.bundleURL
      .deletingLastPathComponent()
      .deletingLastPathComponent()
    let url = appBundleURL
      .appendingPathComponent("Frameworks/App.framework/flutter_assets")
      .appendingPathComponent(asset)
    return FileManager.default.fileExists(atPath: url.path) ? url.path : nil
  }

  guard let file = path.hasPrefix("/") ? path : assetFile(path),
    let source = CGImageSourceCreateWithURL(URL(fileURLWithPath: file) as CFURL, nil)
  else { return nil }
  let displayScale = UITraitCollection.current.displayScale
  let scale = displayScale > 0 ? displayScale : 3
  let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any]
  let pixelWidth = (properties?[kCGImagePropertyPixelWidth] as? NSNumber)?.doubleValue ?? 0
  let pixelHeight = (properties?[kCGImagePropertyPixelHeight] as? NSNumber)?.doubleValue ?? 0
  let orientation = (properties?[kCGImagePropertyOrientation] as? NSNumber)?.intValue ?? 1
  let rotated = (5...8).contains(orientation)
  let sourceSize = CGSize(
    width: rotated ? pixelHeight : pixelWidth, height: rotated ? pixelWidth : pixelHeight)
  let maxPixelSize = Int(hwBoundedImageSide(sourceSize, widthPt, heightPt, family, scale))
  guard maxPixelSize > 0 else { return nil }
  let options: [CFString: Any] = [
    kCGImageSourceCreateThumbnailFromImageAlways: true,
    kCGImageSourceCreateThumbnailWithTransform: true,
    kCGImageSourceShouldCacheImmediately: true,
    kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
  ]
  guard
    let thumbnail = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
  else { return nil }
  return UIImage(cgImage: thumbnail, scale: scale, orientation: .up)
}''',
    kotlin: r'''
private val hwDecodedImages = mutableMapOf<String, WeakReference<Bitmap>>()

private fun hwDecodeImage(
    context: Context,
    path: String,
    widthDp: Double?,
    heightDp: Double?,
): Bitmap? {
    val file = if (path.startsWith("/")) File(path) else null
    val metrics = context.resources.displayMetrics
    val key =
        listOf(
            path,
            file?.lastModified(),
            file?.length(),
            widthDp,
            heightDp,
            metrics.density,
            metrics.widthPixels,
            metrics.heightPixels,
        ).joinToString("|")
    synchronized(hwDecodedImages) { hwDecodedImages[key]?.get()?.let { return it } }

    fun decode(options: BitmapFactory.Options): Bitmap? =
        if (path.startsWith("/")) {
            BitmapFactory.decodeFile(path, options)
        } else {
            context.assets.open("flutter_assets/$path").use {
                BitmapFactory.decodeStream(it, null, options)
            }
        }

    fun sampleSize(bounds: BitmapFactory.Options): Int {
        if (bounds.outWidth <= 0 || bounds.outHeight <= 0) return 1
        val fallback = minOf(metrics.widthPixels, metrics.heightPixels)
        val widthPx = widthDp?.let { (it * metrics.density).toInt() }
        val heightPx = heightDp?.let { (it * metrics.density).toInt() }
        val targetWidth = widthPx
            ?: heightPx?.let {
                (it.toLong() * bounds.outWidth / bounds.outHeight).toInt().coerceAtLeast(1)
            }
            ?: fallback
        val targetHeight = heightPx
            ?: widthPx?.let {
                (it.toLong() * bounds.outHeight / bounds.outWidth).toInt().coerceAtLeast(1)
            }
            ?: fallback
        if (targetWidth <= 0 || targetHeight <= 0) return 1
        var sampleSize = 1
        while (bounds.outWidth / (sampleSize * 2) >= targetWidth &&
            bounds.outHeight / (sampleSize * 2) >= targetHeight) {
            sampleSize *= 2
        }
        return sampleSize
    }

    val bitmap = try {
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        decode(bounds)
        if (bounds.outWidth <= 0 || bounds.outHeight <= 0) {
            null
        } else {
            decode(
                BitmapFactory.Options().apply { inSampleSize = sampleSize(bounds) },
            )
        }
    } catch (_: Exception) {
        null
    } ?: return null
    synchronized(hwDecodedImages) {
        hwDecodedImages.values.removeAll { it.get() == null }
        hwDecodedImages[key] = WeakReference(bitmap)
    }
    return bitmap
}''',
    kotlinImports: {
      'import android.content.Context',
      'import android.graphics.Bitmap',
      'import android.graphics.BitmapFactory',
      'import java.io.File',
      'import java.lang.ref.WeakReference',
    },
    swiftImports: {'import ImageIO', 'import WidgetKit'},
    dependencies: [HWNativeHelper.hwBoundedImageSide],
    localeDependent: false,
  ),

  /// Whether there is an image to display for a stored value.
  ///
  /// Routes the value the way [hwDecodeImage] does — an absolute path is a file
  /// the app saved, anything else a Flutter asset key — and answers for the one
  /// it lands on: the file is on disk, or the key names an asset that shipped
  /// with the app. Nothing stored, or an empty string a cleared key can read
  /// back as, is absent on both platforms.
  hwImageExists(
    swift: '''
func hwImageExists(_ path: String?) -> Bool {
  guard let path, !path.isEmpty else { return false }
  if path.hasPrefix("/") {
    return FileManager.default.fileExists(atPath: path)
  }
  let asset = Bundle.main.bundleURL
    .deletingLastPathComponent()
    .deletingLastPathComponent()
    .appendingPathComponent("Frameworks/App.framework/flutter_assets")
    .appendingPathComponent(path)
  return FileManager.default.fileExists(atPath: asset.path)
}''',
    kotlin: r'''
private fun hwImageExists(context: Context, path: String?): Boolean {
    if (path.isNullOrEmpty()) return false
    if (path.startsWith("/")) return File(path).exists()
    return try {
        context.assets.open("flutter_assets/$path").close()
        true
    } catch (_: Exception) {
        false
    }
}''',
    kotlinImports: {
      'import android.content.Context',
      'import java.io.File',
    },
    localeDependent: false,
  ),

  /// Loads an image set of an asset catalog by name.
  ///
  /// The widget extension's own catalogs are searched first, then those of the
  /// containing app, whose bundle is two levels up from the extension's at
  /// `Runner.app/PlugIns/<name>.appex`, as it is for [hwDecodeImage]. A name
  /// no catalog holds is null, never a throw at render time.
  ///
  /// The image is referenced by name rather than wrapped as a `UIImage`, which
  /// would scale a vector image set as a bitmap. It is decorative because a
  /// named `Image` is otherwise announced by its asset name.
  ///
  /// An image with more pixels than [hwBoundedImageSide] allows for the widget
  /// family is redrawn at its declared size instead, in the variant of the
  /// current color scheme.
  ///
  /// Android has no counterpart: a native asset is a compile-time `R`
  /// reference there, so the helper declares no Kotlin body.
  hwNativeImage(
    swift: r'''
func hwNativeImage(
  _ name: String, _ widthPt: Double?, _ heightPt: Double?, _ environment: EnvironmentValues
) -> Image? {
  let extensionURL = Bundle.main.bundleURL
  let appBundle = extensionURL.pathExtension == "appex"
    ? Bundle(url: extensionURL.deletingLastPathComponent().deletingLastPathComponent()) : nil
  let style: UIUserInterfaceStyle = environment.colorScheme == .dark ? .dark : .light
  let traits: UITraitCollection
  if #available(iOS 17.0, *) {
    traits = UITraitCollection.current.modifyingTraits { $0.userInterfaceStyle = style }
  } else {
    traits = UITraitCollection(traitsFrom: [
      .current, UITraitCollection(userInterfaceStyle: style),
    ])
  }
  for case let bundle? in [Bundle.main, appBundle] {
    guard let image = UIImage(named: name, in: bundle, compatibleWith: traits) else { continue }
    let family = environment.widgetFamily
    let scale = environment.displayScale
    let source = CGSize(
      width: image.size.width * image.scale, height: image.size.height * image.scale)
    let side = max(source.width, source.height)
    if side <= hwBoundedImageSide(source, nil, nil, family, scale) {
      return Image(decorative: name, bundle: bundle)
    }
    let factor = hwBoundedImageSide(source, widthPt, heightPt, family, scale) / side
    let size = CGSize(
      width: max(1, (source.width * factor).rounded()),
      height: max(1, (source.height * factor).rounded()))
    let format = UIGraphicsImageRendererFormat()
    format.scale = 1
    format.preferredRange = .standard
    let scaled = UIGraphicsImageRenderer(size: size, format: format).image { _ in
      image.draw(in: CGRect(origin: .zero, size: size))
    }
    guard let cgImage = scaled.cgImage else { return nil }
    return Image(decorative: cgImage, scale: scale)
      .renderingMode(image.renderingMode == .alwaysTemplate ? .template : nil)
  }
  return nil
}''',
    swiftImports: {'import SwiftUI', 'import WidgetKit'},
    dependencies: [HWNativeHelper.hwBoundedImageSide],
    localeDependent: false,
  ),

  /// Loads a font file into a SwiftUI `Font`, or null when it holds no font.
  ///
  /// Creating the font from the file's own descriptor needs no registration
  /// with the process, and registering would be actively harmful: two widgets
  /// subset the same icon font down to different glyphs, and the two files
  /// share a PostScript name the process would refuse the second of.
  ///
  /// The descriptor and the built font are each cached by path (and size, for
  /// the font) behind a recursive lock — recursive because resolving a font
  /// re-enters it for the descriptor.
  ///
  /// Android has no counterpart — a typeface comes out of the core plugin's
  /// `HomeWidgetFonts`, which caches there — so the helper declares no Kotlin
  /// body and nothing is emitted for it there.
  hwFontFromURL(
    swift: r'''
private final class HWFontCache: @unchecked Sendable {
  static let shared = HWFontCache()

  private let lock = NSRecursiveLock()
  private var descriptors: [String: CTFontDescriptor?] = [:]
  private var fonts: [String: Font?] = [:]

  func font(_ key: String, _ size: CGFloat, _ build: () -> Font?) -> Font? {
    lock.lock()
    defer { lock.unlock() }
    let cacheKey = "\(key)|\(size)"
    if let cached = fonts[cacheKey] { return cached }
    let font = build()
    fonts[cacheKey] = font
    return font
  }

  func descriptor(_ url: URL) -> CTFontDescriptor? {
    lock.lock()
    defer { lock.unlock() }
    let path = url.path
    if let known = descriptors[path] { return known }
    let parsed = (CTFontManagerCreateFontDescriptorsFromURL(url as CFURL)
      as? [CTFontDescriptor])?.first
    descriptors[path] = parsed
    return parsed
  }
}

func hwFontFromURL(_ url: URL, _ size: CGFloat) -> Font? {
  return HWFontCache.shared.font(url.path, size) { () -> Font? in
    guard let descriptor = HWFontCache.shared.descriptor(url) else { return nil }
    return Font(CTFontCreateWithFontDescriptor(descriptor, size, nil))
  }
}''',
    swiftImports: {'import CoreText', 'import SwiftUI'},
    localeDependent: false,
  ),

  /// Reads a text font in place out of the app's `flutter_assets`.
  ///
  /// The widget extension is installed at `Runner.app/PlugIns/<name>.appex`, so
  /// the containing app bundle — and with it `flutter_assets` — is two levels
  /// up from the extension's own bundle, exactly as it is for an asset image. A
  /// missing or unreadable file falls back to the system font rather than
  /// leaving the text unrendered.
  ///
  /// Swift only, for the reason [hwFontFromURL] gives.
  hwAssetFont(
    swift: '''
func hwAssetFont(_ asset: String, _ size: CGFloat) -> Font {
  let font = HWFontCache.shared.font("asset:" + asset, size) { () -> Font? in
    let url = Bundle.main.bundleURL
      .deletingLastPathComponent()
      .deletingLastPathComponent()
      .appendingPathComponent("Frameworks/App.framework/flutter_assets")
      .appendingPathComponent(asset)
    guard FileManager.default.fileExists(atPath: url.path) else { return nil }
    return hwFontFromURL(url, size)
  }
  return font ?? .system(size: size)
}''',
    swiftImports: {'import SwiftUI'},
    dependencies: [HWNativeHelper.hwFontFromURL],
    localeDependent: false,
  ),

  /// Reads a font copied into the widget extension itself, which is where the
  /// subset icon fonts land.
  ///
  /// The extension owns the file, so its name is enough to find it; the
  /// extensions are tried in the order a font file is usually shipped in and
  /// fall back to the system font when none of them is there.
  ///
  /// Swift only, for the reason [hwFontFromURL] gives.
  hwBundledFont(
    swift: '''
func hwBundledFont(_ name: String, size: CGFloat) -> Font {
  let font = HWFontCache.shared.font("bundle:" + name, size) { () -> Font? in
    for ext in ["otf", "ttf", "ttc"] {
      guard let url = Bundle.main.url(forResource: name, withExtension: ext)
      else { continue }
      if let font = hwFontFromURL(url, size) { return font }
    }
    return nil
  }
  return font ?? .system(size: size)
}''',
    swiftImports: {'import SwiftUI'},
    dependencies: [HWNativeHelper.hwFontFromURL],
    localeDependent: false,
  ),

  /// Renders a text font family at a weight and slant, whichever file that is.
  ///
  /// Which file a family resolves to is not decided when the widget is
  /// generated: the app's `FontManifest.json` ships next to the fonts in
  /// `flutter_assets` and says which file carries which weight and slant, so
  /// the lookup runs on device and follows a pubspec that changed since. The
  /// manifest is parsed once per process and kept behind a lock, as a widget
  /// renders on whichever thread WidgetKit hands it.
  ///
  /// The file is picked the way Flutter picks it: one of the requested slant
  /// always beats one of the wrong slant, an exact weight beats every other
  /// weight, and otherwise the nearest weight wins — looking down from a light
  /// target and up from a heavy one. An undeclared family falls back to the
  /// system font, though `home_widget_cli` rejects one at generation time.
  ///
  /// Android has the same lookup in the core plugin's
  /// `HomeWidgetFonts.typeface`, so the helper declares no Kotlin body.
  hwFont(
    swift: '''
private final class HWFontManifest: @unchecked Sendable {
  struct Variant {
    let asset: String
    let weight: Int
    let italic: Bool
  }

  static let shared = HWFontManifest()

  private let lock = NSLock()
  private var families: [String: [Variant]]?

  func variants(of family: String) -> [Variant] {
    lock.lock()
    defer { lock.unlock() }
    if families == nil { families = HWFontManifest.read() }
    return families?[family] ?? []
  }

  private static func read() -> [String: [Variant]] {
    let url = Bundle.main.bundleURL
      .deletingLastPathComponent()
      .deletingLastPathComponent()
      .appendingPathComponent("Frameworks/App.framework/flutter_assets")
      .appendingPathComponent("FontManifest.json")
    guard let data = try? Data(contentsOf: url),
      let entries = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]]
    else { return [:] }

    var families: [String: [Variant]] = [:]
    for entry in entries {
      guard let family = entry["family"] as? String,
        let fonts = entry["fonts"] as? [[String: Any]]
      else { continue }
      let variants = fonts.compactMap { font -> Variant? in
        guard let asset = font["asset"] as? String else { return nil }
        return Variant(
          asset: asset,
          weight: font["weight"] as? Int ?? 400,
          italic: font["style"] as? String == "italic")
      }
      if !variants.isEmpty { families[family] = variants }
    }
    return families
  }
}

func hwFont(_ family: String, _ weight: Int, _ italic: Bool, _ size: CGFloat) -> Font {
  let variants = HWFontManifest.shared.variants(of: family)
  let matchingStyle = variants.filter { \$0.italic == italic }
  let pool = matchingStyle.isEmpty ? variants : matchingStyle
  if let exact = pool.first(where: { \$0.weight == weight }) {
    return hwAssetFont(exact.asset, size)
  }
  let lighter = pool.filter { \$0.weight < weight }.sorted { \$0.weight > \$1.weight }
  let heavier = pool.filter { \$0.weight > weight }.sorted { \$0.weight < \$1.weight }
  guard let nearest = (weight <= 400 ? lighter + heavier : heavier + lighter).first
  else { return .system(size: size) }
  return hwAssetFont(nearest.asset, size)
}''',
    swiftImports: {'import SwiftUI'},
    dependencies: [HWNativeHelper.hwAssetFont],
    localeDependent: false,
  ),

  /// The modifier rendering a font of a fixed size scaled by the text size the
  /// viewer set, the way a role font such as `.body` follows it by itself.
  ///
  /// `font` builds the font out of the scaled size. Android scales every size
  /// in sp already, so the helper declares no Kotlin body.
  hwScaledFont(
    swift: '''
private struct HWScaledFont: ViewModifier {
  @ScaledMetric private var size: CGFloat
  private let font: (CGFloat) -> Font

  init(size: CGFloat, font: @escaping (CGFloat) -> Font) {
    _size = ScaledMetric(wrappedValue: size)
    self.font = font
  }

  func body(content: Content) -> some View {
    content.font(font(size))
  }
}

func hwScaledFont(_ size: CGFloat, _ font: @escaping (CGFloat) -> Font) -> some ViewModifier {
  return HWScaledFont(size: size, font: font)
}''',
    swiftImports: {'import SwiftUI'},
    localeDependent: false,
  ),

  /// The sp value that renders as `sizeDp` would at the system's default text
  /// size, whatever text size the viewer set; a null size is the app theme's
  /// own text size.
  ///
  /// From API 34 the system scales large text less than small text, so the
  /// size is converted back the way the system converts it there. iOS keeps a
  /// size fixed through the environment, so the helper declares no Swift body.
  hwFixedSp(
    kotlin: '''
private fun hwFixedSp(context: Context, sizeDp: Float?): Float {
    val metrics = context.resources.displayMetrics
    fun spOf(px: Float): Float {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            return TypedValue.deriveDimension(TypedValue.COMPLEX_UNIT_SP, px, metrics)
        }
        @Suppress("DEPRECATION")
        val scaledDensity = metrics.scaledDensity
        return px / scaledDensity
    }
    val dp = sizeDp ?: spOf(TextView(context).textSize)
    return spOf(dp * metrics.density)
}''',
    kotlinImports: {
      'import android.content.Context',
      'import android.os.Build',
      'import android.util.TypedValue',
      'import android.widget.TextView',
    },
    localeDependent: false,
  ),

  /// A stored color, a 32-bit ARGB value, as the color a slot paints with, or
  /// null while nothing is stored.
  ///
  /// The value is read as its low 32 bits, so a color stored as a signed or as
  /// an unsigned number reads the same.
  hwColor(
    swift: '''
func hwColor(_ argb: Int?) -> Color? {
  guard let argb else { return nil }
  let value = UInt32(truncatingIfNeeded: argb)
  return Color(
    .sRGB,
    red: Double((value >> 16) & 0xFF) / 255,
    green: Double((value >> 8) & 0xFF) / 255,
    blue: Double(value & 0xFF) / 255,
    opacity: Double((value >> 24) & 0xFF) / 255)
}''',
    swiftImports: {'import SwiftUI'},
    kotlin: '''
private fun hwColor(argb: Long?) =
    argb?.let { ColorProvider(day = Color(it.toInt()), night = Color(it.toInt())) }''',
    kotlinImports: {
      'import androidx.compose.ui.graphics.Color',
      'import androidx.glance.color.ColorProvider',
    },
    localeDependent: false,
  ),

  /// A gradient as a value, `HwGradientValue`, and what paints one.
  ///
  /// `hwGradient` builds the value out of its colors, or returns null when
  /// any color has none. The points are unit coordinates — x from the start
  /// edge to the end edge, y from the top — and the whole gradient is
  /// mirrored where the layout runs right to left, save for one an app stored
  /// with absolute points, whose x runs from the left; a radial radius is a
  /// fraction of the shortest side, an elliptical one of the width
  /// horizontally and of the height vertically, and sweep angles are radians
  /// clockwise from the end edge, drawn as a full turn whose stops are
  /// rescaled to the angles, the first color before them and the last one
  /// after them.
  ///
  /// SwiftUI draws it with `HwGradientView`, and `HwGradientBackground` fills
  /// a rounded box with it, or with a fallback color while it has no value.
  /// SwiftUI blends a gradient perceptually by itself, and WidgetKit drops the
  /// color space asked for with `Gradient.colorSpace`. So the view splits each
  /// pair of colors into 16 steps mixed in sRGB with premultiplied alpha,
  /// unless the value came through [hwPerceptual].
  /// Glance has no gradient: `hwGradientBackground` sets a bitmap of it as the
  /// background, drawn at the pixel size of the box given, at most 256 px on
  /// its long side, or 256 px square without one, and kept weakly per
  /// gradient, size, mirroring and density. The bitmap reports a size of
  /// about one pixel, so a box sized by its content is not stretched to it.
  /// A directional gradient is mirrored in a right-to-left layout, which a
  /// language switch changes, so this helper depends on the locale.
  ///
  /// The Kotlin value type is named after the widget, see [kotlinIn], since
  /// two files of one package cannot both declare it.
  hwGradient(
    swift: '''
enum HwGradientKind: String {
  case linear, radial, elliptical, sweep
}

struct HwGradientValue {
  let kind: HwGradientKind
  let colors: [Color]
  let stops: [Double]?
  let points: [Double]
  let radius: Double
  let startAngle: Double
  let endAngle: Double
  let absolute: Bool
  var perceptual = false
}

func hwGradient(
  _ kind: HwGradientKind,
  colors: [Color?],
  stops: [Double]?,
  points: [Double],
  radius: Double = 0,
  startAngle: Double = 0,
  endAngle: Double = 0,
  absolute: Bool = false
) -> HwGradientValue? {
  var resolved: [Color] = []
  for color in colors {
    guard let color else { return nil }
    resolved.append(color)
  }
  return HwGradientValue(
    kind: kind, colors: resolved, stops: stops, points: points, radius: radius,
    startAngle: startAngle, endAngle: endAngle, absolute: absolute)
}

struct HwGradientView: View {
  let value: HwGradientValue

  @Environment(\\.colorScheme) private var colorScheme

  private func point(_ index: Int) -> UnitPoint {
    UnitPoint(x: value.points[index], y: value.points[index + 1])
  }

  private var stops: [(color: Color, location: Double)] {
    let count = value.colors.count
    let locations =
      value.stops ?? (0..<count).map { count > 1 ? Double(\$0) / Double(count - 1) : 0 }
    let stops = zip(value.colors, locations).map { (color: \$0, location: \$1) }
    if value.perceptual { return stops }
    return stops.prefix(1)
      + zip(stops, stops.dropFirst()).flatMap { steps(from: \$0, to: \$1) + [\$1] }
  }

  private func steps(
    from start: (color: Color, location: Double), to end: (color: Color, location: Double)
  ) -> [(color: Color, location: Double)] {
    let span = end.location - start.location
    guard span > 0 else { return [] }
    let from = premultiplied(start.color)
    let to = premultiplied(end.color)
    return (1..<16).map { step in
      let fraction = Double(step) / 16
      let mixed = zip(from, to).map { \$0 + (\$1 - \$0) * fraction }
      let alpha = mixed[3]
      let color =
        alpha > 0
        ? Color(
          .sRGB, red: mixed[0] / alpha, green: mixed[1] / alpha, blue: mixed[2] / alpha,
          opacity: alpha)
        : Color.clear
      return (color: color, location: start.location + span * fraction)
    }
  }

  private func premultiplied(_ color: Color) -> [Double] {
    var red: CGFloat = 0
    var green: CGFloat = 0
    var blue: CGFloat = 0
    var alpha: CGFloat = 0
    UIColor(color)
      .resolvedColor(
        with: UITraitCollection(userInterfaceStyle: colorScheme == .dark ? .dark : .light)
      )
      .getRed(&red, green: &green, blue: &blue, alpha: &alpha)
    return [Double(red * alpha), Double(green * alpha), Double(blue * alpha), Double(alpha)]
  }

  private var gradient: Gradient {
    Gradient(stops: stops.map { Gradient.Stop(color: \$0.color, location: CGFloat(\$0.location)) })
  }

  private var sweepGradient: Gradient {
    let turn = 2 * Double.pi
    let span = value.endAngle - value.startAngle
    var stops = self.stops.map {
      Gradient.Stop(
        color: \$0.color, location: CGFloat((value.startAngle + \$0.location * span) / turn))
    }
    if value.startAngle > 0, let first = value.colors.first {
      stops.insert(Gradient.Stop(color: first, location: 0), at: 0)
    }
    if value.endAngle < turn, let last = value.colors.last {
      stops.append(Gradient.Stop(color: last, location: 1))
    }
    return Gradient(stops: stops)
  }

  var body: some View {
    gradientView.flipsForRightToLeftLayoutDirection(!value.absolute)
  }

  @ViewBuilder private var gradientView: some View {
    switch value.kind {
    case .linear:
      LinearGradient(gradient: gradient, startPoint: point(0), endPoint: point(2))
    case .radial:
      GeometryReader { proxy in
        RadialGradient(
          gradient: gradient,
          center: point(0),
          startRadius: 0,
          endRadius: CGFloat(value.radius) * min(proxy.size.width, proxy.size.height))
      }
    case .elliptical:
      if #available(iOS 15.0, macOS 12.0, tvOS 15.0, watchOS 8.0, *) {
        EllipticalGradient(
          gradient: gradient, center: point(0), startRadiusFraction: 0,
          endRadiusFraction: CGFloat(value.radius))
      } else {
        GeometryReader { proxy in
          RadialGradient(
            gradient: gradient, center: point(0), startRadius: 0,
            endRadius: CGFloat(value.radius) * proxy.size.width
          )
          .frame(width: proxy.size.width, height: proxy.size.width)
          .scaleEffect(
            x: 1, y: proxy.size.height / max(proxy.size.width, 1), anchor: .topLeading)
        }
      }
    case .sweep:
      AngularGradient(
        gradient: sweepGradient, center: point(0), startAngle: .zero,
        endAngle: .radians(2 * Double.pi))
    }
  }
}

struct HwGradientBackground: View {
  let gradient: HwGradientValue?
  let fallback: Color?
  let cornerRadius: CGFloat

  var body: some View {
    if let gradient {
      HwGradientView(value: gradient).clipShape(RoundedRectangle(cornerRadius: cornerRadius))
    } else if let fallback {
      RoundedRectangle(cornerRadius: cornerRadius).fill(fallback)
    }
  }
}''',
    swiftImports: {'import SwiftUI'},
    kotlin: '''
private data class HwGradientValue(
    val kind: String,
    val colors: List<Int>,
    val stops: List<Float>?,
    val points: List<Float>,
    val radius: Float,
    val startAngle: Float,
    val endAngle: Float,
    val absolute: Boolean,
)

private fun hwGradient(
    context: Context,
    kind: String,
    colors: List<androidx.glance.unit.ColorProvider?>,
    stops: List<Float>?,
    points: List<Float>,
    radius: Float = 0f,
    startAngle: Float = 0f,
    endAngle: Float = 0f,
): HwGradientValue? {
    val resolved = colors.map { it?.getColor(context)?.toArgb() ?: return null }
    return HwGradientValue(kind, resolved, stops, points, radius, startAngle, endAngle, false)
}

private val hwGradientBitmaps = mutableMapOf<String, WeakReference<Bitmap>>()

private fun hwGradientBitmap(
    context: Context,
    gradient: HwGradientValue,
    widthDp: Float?,
    heightDp: Float?,
): Bitmap {
    val metrics = context.resources.displayMetrics
    val sized = widthDp != null && heightDp != null && widthDp > 0f && heightDp > 0f
    val boxWidth = if (sized) widthDp!! * metrics.density else 256f
    val boxHeight = if (sized) heightDp!! * metrics.density else 256f
    val scale = minOf(1f, 256f / maxOf(boxWidth, boxHeight))
    val width = (boxWidth * scale).roundToInt().coerceAtLeast(1)
    val height = (boxHeight * scale).roundToInt().coerceAtLeast(1)
    val rtl = context.resources.configuration.layoutDirection == View.LAYOUT_DIRECTION_RTL
    val densityDpi = metrics.densityDpi
    val mirrored = rtl && !gradient.absolute
    val key = listOf(gradient, width, height, mirrored, densityDpi).joinToString("|")
    synchronized(hwGradientBitmaps) { hwGradientBitmaps[key]?.get()?.let { return it } }

    fun x(value: Float) = value * width
    fun y(value: Float) = value * height
    val points = gradient.points
    val colors = gradient.colors.toIntArray()
    val stops = gradient.stops?.toFloatArray()
    val shader =
        when (gradient.kind) {
            "radial" ->
                RadialGradient(
                    x(points[0]),
                    y(points[1]),
                    (gradient.radius * minOf(width, height)).coerceAtLeast(0.01f),
                    colors,
                    stops,
                    Shader.TileMode.CLAMP,
                )
            "elliptical" ->
                RadialGradient(
                        x(points[0]),
                        y(points[1]),
                        (gradient.radius * width).coerceAtLeast(0.01f),
                        colors,
                        stops,
                        Shader.TileMode.CLAMP,
                    )
                    .apply {
                        setLocalMatrix(
                            Matrix().apply {
                                setScale(1f, height.toFloat() / width, x(points[0]), y(points[1]))
                            }
                        )
                    }
            "sweep" -> {
                val turn = (2 * PI).toFloat()
                val count = gradient.colors.size
                val span = gradient.endAngle - gradient.startAngle
                val positions =
                    (gradient.stops ?: List(count) { if (count > 1) it / (count - 1f) else 0f })
                        .map { (gradient.startAngle + it * span) / turn }
                        .toMutableList()
                val sweepColors = gradient.colors.toMutableList()
                if (gradient.startAngle > 0f) {
                    positions.add(0, 0f)
                    sweepColors.add(0, gradient.colors.first())
                }
                if (gradient.endAngle < turn) {
                    positions.add(1f)
                    sweepColors.add(gradient.colors.last())
                }
                SweepGradient(
                    x(points[0]),
                    y(points[1]),
                    sweepColors.toIntArray(),
                    positions.toFloatArray(),
                )
            }
            else ->
                LinearGradient(
                    x(points[0]),
                    y(points[1]),
                    x(points[2]),
                    y(points[3]),
                    colors,
                    stops,
                    Shader.TileMode.CLAMP,
                )
        }
    val bitmap = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
    val canvas = Canvas(bitmap)
    if (mirrored) canvas.scale(-1f, 1f, width / 2f, height / 2f)
    canvas.drawPaint(Paint(Paint.ANTI_ALIAS_FLAG).apply { this.shader = shader })
    bitmap.density = minOf(width, height) * densityDpi
    synchronized(hwGradientBitmaps) {
        hwGradientBitmaps.values.removeAll { it.get() == null }
        hwGradientBitmaps[key] = WeakReference(bitmap)
    }
    return bitmap
}

private fun GlanceModifier.hwGradientBackground(
    context: Context,
    gradient: HwGradientValue?,
    fallback: androidx.glance.unit.ColorProvider?,
    widthDp: Float? = null,
    heightDp: Float? = null,
): GlanceModifier =
    when {
        gradient != null ->
            background(
                ImageProvider(hwGradientBitmap(context, gradient, widthDp, heightDp)),
                ContentScale.FillBounds,
            )
        fallback != null -> background(fallback)
        else -> this
    }''',
    kotlinImports: {
      'import android.content.Context',
      'import android.graphics.Bitmap',
      'import android.graphics.Canvas',
      'import android.graphics.LinearGradient',
      'import android.graphics.Matrix',
      'import android.graphics.Paint',
      'import android.graphics.RadialGradient',
      'import android.graphics.Shader',
      'import android.graphics.SweepGradient',
      'import android.view.View',
      'import androidx.compose.ui.graphics.toArgb',
      'import androidx.glance.GlanceModifier',
      'import androidx.glance.ImageProvider',
      'import androidx.glance.background',
      'import androidx.glance.layout.ContentScale',
      'import java.lang.ref.WeakReference',
      'import kotlin.math.PI',
      'import kotlin.math.roundToInt',
    },
  ),

  /// The bitmaps of a gradient in either appearance, which the launcher
  /// switches between itself, or null when neither has a value.
  ///
  /// `gradient` builds the value against the context it is handed, the one
  /// of the light or the dark appearance; each side without a value falls
  /// back to the other. Where the launcher does not switch by itself only the
  /// current appearance is drawn.
  hwGradientImages(
    kotlin: '''
private inline fun hwGradientImages(
    context: Context,
    widthDp: Float?,
    heightDp: Float?,
    gradient: (Context) -> HwGradientValue?,
): HomeWidgetAppearance.DayNight<Bitmap>? {
    val day = HomeWidgetAppearance.configurationContext(context, night = false)
    val night = HomeWidgetAppearance.configurationContext(context, night = true)
    return HomeWidgetAppearance.pick(
        context,
        { gradient(day)?.let { hwGradientBitmap(day, it, widthDp, heightDp) } },
        { gradient(night)?.let { hwGradientBitmap(night, it, widthDp, heightDp) } },
    )
}''',
    kotlinImports: {
      'import android.content.Context',
      'import android.graphics.Bitmap',
      'import es.antonborri.home_widget.HomeWidgetAppearance',
    },
    dependencies: [HWNativeHelper.hwGradient],
    localeDependent: false,
  ),

  /// A gradient an app stored, a JSON object, as the value [hwGradient]
  /// paints, or null while nothing readable is stored.
  ///
  /// The object holds `type` (`linear`, `radial` or `sweep`), `colors` as
  /// 32-bit ARGB values, optional `stops`, `points` in unit coordinates
  /// (begin and end, or a center), `radius`, `angles` and `absolute`, true
  /// where the points do not follow the layout direction. Anything else —
  /// not JSON, a missing or mistyped member, stops not matching the colors —
  /// counts as no value.
  hwDecodeGradient(
    swift: '''
func hwDecodeGradient(_ raw: String?) -> HwGradientValue? {
  guard let raw, let data = raw.data(using: .utf8),
    let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
    let kind = (json["type"] as? String).flatMap(HwGradientKind.init(rawValue:)), kind != .elliptical,
    let argb = json["colors"] as? [NSNumber], argb.count >= 2,
    let points = (json["points"] as? [NSNumber])?.map({ \$0.doubleValue }),
    points.count == (kind == .linear ? 4 : 2)
  else { return nil }
  let stops = (json["stops"] as? [NSNumber])?.map { \$0.doubleValue }
  let radius = (json["radius"] as? NSNumber)?.doubleValue ?? 0.5
  let angles = (json["angles"] as? [NSNumber])?.map { \$0.doubleValue } ?? [0, 2 * Double.pi]
  guard json["stops"] == nil || stops?.count == argb.count, radius > 0, angles.count == 2,
    angles[0] < angles[1]
  else { return nil }
  let colors = argb.map { number -> Color in
    let value = UInt32(truncatingIfNeeded: number.int64Value)
    return Color(
      .sRGB,
      red: Double((value >> 16) & 0xFF) / 255,
      green: Double((value >> 8) & 0xFF) / 255,
      blue: Double(value & 0xFF) / 255,
      opacity: Double((value >> 24) & 0xFF) / 255)
  }
  return hwGradient(
    kind, colors: colors, stops: stops, points: points, radius: radius,
    startAngle: angles[0], endAngle: angles[1], absolute: json["absolute"] as? Bool ?? false)
}''',
    swiftImports: {'import SwiftUI'},
    kotlin: '''
private fun hwDecodeGradient(raw: String?): HwGradientValue? {
    if (raw == null) return null
    return runCatching {
        val json = JSONObject(raw)
        val kind = json.getString("type")
        val colorsJson = json.getJSONArray("colors")
        val colors = List(colorsJson.length()) { colorsJson.getLong(it).toInt() }
        val stops =
            json.optJSONArray("stops")?.let { array ->
                List(array.length()) { array.getDouble(it).toFloat() }
            }
        val pointsJson = json.getJSONArray("points")
        val points = List(pointsJson.length()) { pointsJson.getDouble(it).toFloat() }
        val radius = json.optDouble("radius", 0.5).toFloat()
        val angles = json.optJSONArray("angles")
        val startAngle = angles?.getDouble(0)?.toFloat() ?: 0f
        val endAngle = angles?.getDouble(1)?.toFloat() ?: (2 * PI).toFloat()
        val valid =
            kind in setOf("linear", "radial", "sweep") &&
                colors.size >= 2 &&
                (stops == null || stops.size == colors.size) &&
                points.size == (if (kind == "linear") 4 else 2) &&
                radius > 0f &&
                startAngle < endAngle
        if (!valid) {
            null
        } else {
            HwGradientValue(
                kind,
                colors,
                stops,
                points,
                radius,
                startAngle,
                endAngle,
                json.optBoolean("absolute", false),
            )
        }
    }.getOrNull()
}''',
    kotlinImports: {
      'import kotlin.math.PI',
      'import org.json.JSONObject',
    },
    dependencies: [HWNativeHelper.hwGradient],
    localeDependent: false,
  ),

  /// A gradient blended in a perceptual color space rather than in sRGB.
  ///
  /// SwiftUI blends in one itself. An Android shader only blends in sRGB, so
  /// each pair of colors is split into 16 steps of the colors in between, their
  /// alpha premultiplied and mixed in Oklab, the way SwiftUI does it. A pair at
  /// one stop stays the hard edge it is.
  hwPerceptual(
    swift: '''
func hwPerceptual(_ gradient: HwGradientValue?) -> HwGradientValue? {
  var blended = gradient
  blended?.perceptual = true
  return blended
}''',
    kotlin: '''
private fun hwPerceptual(gradient: HwGradientValue?): HwGradientValue? {
    if (gradient == null) return null

    fun toLinear(channel: Int): Double {
        val value = channel / 255.0
        return if (value <= 0.04045) value / 12.92 else ((value + 0.055) / 1.055).pow(2.4)
    }

    fun fromLinear(value: Double): Int {
        val linear = value.coerceIn(0.0, 1.0)
        val encoded =
            if (linear <= 0.0031308) linear * 12.92 else 1.055 * linear.pow(1 / 2.4) - 0.055
        return (encoded * 255).roundToInt()
    }

    fun toOklab(argb: Int): DoubleArray {
        val red = toLinear((argb shr 16) and 0xFF)
        val green = toLinear((argb shr 8) and 0xFF)
        val blue = toLinear(argb and 0xFF)
        val l = Math.cbrt(0.4122214708 * red + 0.5363325363 * green + 0.0514459929 * blue)
        val m = Math.cbrt(0.2119034982 * red + 0.6806995451 * green + 0.1073969566 * blue)
        val s = Math.cbrt(0.0883024619 * red + 0.2817188376 * green + 0.6299787005 * blue)
        val alpha = (argb ushr 24) / 255.0
        return doubleArrayOf(
            alpha * (0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s),
            alpha * (1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s),
            alpha * (0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s),
            alpha,
        )
    }

    fun mix(from: DoubleArray, to: DoubleArray, fraction: Double): Int {
        val alpha = from[3] + (to[3] - from[3]) * fraction
        if (alpha <= 0.0) return 0
        val (lightness, a, b) = List(3) { (from[it] + (to[it] - from[it]) * fraction) / alpha }
        val l = (lightness + 0.3963377774 * a + 0.2158037573 * b).pow(3)
        val m = (lightness - 0.1055613458 * a - 0.0638541728 * b).pow(3)
        val s = (lightness - 0.0894841775 * a - 1.2914855480 * b).pow(3)
        val red = fromLinear(4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s)
        val green = fromLinear(-1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s)
        val blue = fromLinear(-0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s)
        return ((alpha * 255).roundToInt() shl 24) or (red shl 16) or (green shl 8) or blue
    }

    val last = gradient.colors.lastIndex
    val positions = gradient.stops ?: List(last + 1) { it / last.toFloat() }
    val colors = mutableListOf<Int>()
    val stops = mutableListOf<Float>()
    for (index in 0 until last) {
        colors.add(gradient.colors[index])
        stops.add(positions[index])
        val span = positions[index + 1] - positions[index]
        if (span <= 0f) continue
        val from = toOklab(gradient.colors[index])
        val to = toOklab(gradient.colors[index + 1])
        for (step in 1 until 16) {
            colors.add(mix(from, to, step / 16.0))
            stops.add(positions[index] + span * step / 16f)
        }
    }
    colors.add(gradient.colors[last])
    stops.add(positions[last])
    return gradient.copy(colors = colors, stops = stops)
}''',
    kotlinImports: {
      'import kotlin.math.pow',
      'import kotlin.math.roundToInt',
    },
    dependencies: [HWNativeHelper.hwGradient],
    localeDependent: false,
  ),

  /// The color stored under a preferences key, or null while none is.
  ///
  /// A Dart int is stored as an Int only while it fits 32 bits, and an opaque
  /// color does not. A value of any other kind, left by an older version of
  /// the app, counts as missing. Every default is a valid color, so the key is
  /// read under two of them: only a stored value comes back as both, and a key
  /// removed while it is read is missing rather than transparent black.
  hwReadColor(
    kotlin: '''
private fun hwReadColor(prefs: SharedPreferences, key: String): Long? =
    runCatching { prefs.getLong(key, 0L).takeIf { it == prefs.getLong(key, 1L) } }
        .recoverCatching { prefs.getInt(key, 0).takeIf { it == prefs.getInt(key, 1) }?.toLong() }
        .getOrNull()''',
    kotlinImports: {'import android.content.SharedPreferences'},
    localeDependent: false,
  ),

  /// Whether WidgetKit renders the widget in its accented mode: the Home
  /// Screen set to Tinted or Clear.
  ///
  /// False below iOS 16, where the rendering mode does not exist.
  hwIsAccented(
    swift: '''
func hwIsAccented(_ environment: EnvironmentValues) -> Bool {
  if #available(iOS 16.0, *) {
    return environment.widgetRenderingMode == .accented
  }
  return false
}''',
    swiftImports: {'import SwiftUI', 'import WidgetKit'},
    localeDependent: false,
  ),

  /// Whether WidgetKit renders the widget in its vibrant mode: the Lock
  /// Screen and StandBy.
  ///
  /// False below iOS 16, where the rendering mode does not exist.
  hwIsVibrant(
    swift: '''
func hwIsVibrant(_ environment: EnvironmentValues) -> Bool {
  if #available(iOS 16.0, *) {
    return environment.widgetRenderingMode == .vibrant
  }
  return false
}''',
    swiftImports: {'import SwiftUI', 'import WidgetKit'},
    localeDependent: false,
  ),

  /// [image] rendered the way [mode] — the name of a
  /// `WidgetAccentedRenderingMode` — asks for while the Home Screen is set to
  /// Tinted or Clear.
  ///
  /// `widgetAccentedRenderingMode` only exists from iOS 18, so below that the
  /// image renders as it is.
  hwAccentedRendering(
    swift: '''
func hwAccentedRendering(_ image: Image, _ mode: String) -> AnyView {
  guard #available(iOS 18.0, *) else { return AnyView(image) }
  let modes: [String: WidgetAccentedRenderingMode] = [
    "accented": .accented,
    "desaturated": .desaturated,
    "accentedDesaturated": .accentedDesaturated,
    "fullColor": .fullColor,
  ]
  return AnyView(image.widgetAccentedRenderingMode(modes[mode]))
}''',
    swiftImports: {'import SwiftUI', 'import WidgetKit'},
    localeDependent: false,
  ),

  /// Whether the system shows the widget in its dark color scheme.
  hwIsNight(
    kotlin: '''
private fun hwIsNight(context: Context): Boolean =
    (context.resources.configuration.uiMode and Configuration.UI_MODE_NIGHT_MASK) ==
        Configuration.UI_MODE_NIGHT_YES''',
    kotlinImports: {
      'import android.content.Context',
      'import android.content.res.Configuration',
    },
    localeDependent: false,
  ),

  /// The variant of an appearance-aware value the widget shows, or null when
  /// none of the ones it may fall back to has a value.
  ///
  /// The rendering-mode variant comes first where it is given, then the one of
  /// the current color scheme, then the other scheme's. Each variant is only
  /// evaluated once the ones before it came up empty.
  ///
  /// Android, which has no rendering modes, picks through [hwDayNight].
  hwAppearance(
    swift: '''
func hwAppearance<T>(
  _ environment: EnvironmentValues,
  light: @autoclosure () -> T?,
  dark: @autoclosure () -> T?,
  accented: @autoclosure () -> T? = nil,
  vibrant: @autoclosure () -> T? = nil
) -> T? {
  if hwIsAccented(environment), let value = accented() { return value }
  if hwIsVibrant(environment), let value = vibrant() { return value }
  if environment.colorScheme == .dark { return dark() ?? light() }
  return light() ?? dark()
}''',
    swiftImports: {'import SwiftUI'},
    dependencies: [HWNativeHelper.hwIsAccented, HWNativeHelper.hwIsVibrant],
    localeDependent: false,
  ),

  /// The case of an `HWChoiceData` the widget shows, which `pick` switches
  /// over the chosen id for.
  ///
  /// Gives the `switch` the optional type every case converts to, which Swift
  /// cannot infer from cases mixing optional and non-optional values. Android
  /// picks with a plain `when`.
  hwChoice(
    swift: '''
func hwChoice<T>(_ pick: () -> T?) -> T? {
  return pick()
}''',
    localeDependent: false,
  ),

  /// The variant of an appearance-aware value the widget shows on Android:
  /// the one of the current night mode, then the other one, or null when
  /// neither has a value.
  ///
  /// Each variant is only evaluated once the one before it came up empty.
  hwDayNight(
    kotlin: '''
private inline fun <T> hwDayNight(context: Context, light: () -> T?, dark: () -> T?): T? =
    if (hwIsNight(context)) dark() ?: light() else light() ?: dark()''',
    kotlinImports: {'import android.content.Context'},
    dependencies: [HWNativeHelper.hwIsNight],
    localeDependent: false,
  ),

  /// The color of a light/dark pair as a `ColorProvider` the launcher
  /// switches between itself, or null when neither side has a value.
  ///
  /// Each side is resolved in the configuration of its own appearance, so a
  /// system role on either side takes the color it has there. A side without
  /// a value falls back to the other one.
  hwAppearanceColor(
    kotlin: '''
private fun hwAppearanceColor(
    context: Context,
    light: androidx.glance.unit.ColorProvider?,
    dark: androidx.glance.unit.ColorProvider?,
): androidx.glance.unit.ColorProvider? {
    val day = light ?: dark ?: return null
    return ColorProvider(
        day = day.getColor(HomeWidgetAppearance.configurationContext(context, night = false)),
        night = (dark ?: day).getColor(HomeWidgetAppearance.configurationContext(context, night = true)),
    )
}''',
    kotlinImports: {
      'import android.content.Context',
      'import androidx.glance.color.ColorProvider',
      'import es.antonborri.home_widget.HomeWidgetAppearance',
    },
    localeDependent: false,
  ),

  /// An `Image` of the bitmaps a light/dark pair holds, which the launcher
  /// switches between itself when they differ: a `RemoteViews` icon pair,
  /// whose bitmaps do not count towards a widget's bitmap memory.
  ///
  /// `tint` is resolved to a color per appearance for the pair. The pair sits
  /// in a `Box` carrying `modifier`, sized by `size`, the image's own size: a
  /// bare `AndroidRemoteViews` takes all the room a stack offers it.
  hwAppearanceImage(
    kotlin: '''
@Composable
private fun HwAppearanceImage(
    modifier: GlanceModifier,
    size: GlanceModifier,
    context: Context,
    images: HomeWidgetAppearance.DayNight<Bitmap>,
    contentDescription: String?,
    contentScale: ContentScale,
    tint: androidx.glance.unit.ColorProvider? = null,
) {
    if (images.day === images.night || Build.VERSION.SDK_INT < Build.VERSION_CODES.S) {
        Image(
            provider = ImageProvider(images.day),
            contentDescription = contentDescription,
            modifier = modifier,
            contentScale = contentScale,
            colorFilter = tint?.let { ColorFilter.tint(it) },
        )
        return
    }
    Box(modifier = modifier) {
        AndroidRemoteViews(
            remoteViews =
                HomeWidgetAppearance.image(
                    context,
                    images.day,
                    images.night,
                    contentDescription,
                    contentScale,
                    tint?.let {
                        HomeWidgetAppearance.DayNight(
                            day = it.getColor(HomeWidgetAppearance.configurationContext(context, night = false)).toArgb(),
                            night = it.getColor(HomeWidgetAppearance.configurationContext(context, night = true)).toArgb(),
                        )
                    },
                ),
            modifier = size,
        )
    }
}''',
    kotlinImports: {
      'import android.content.Context',
      'import android.graphics.Bitmap',
      'import android.os.Build',
      'import androidx.compose.runtime.Composable',
      'import androidx.compose.ui.graphics.toArgb',
      'import androidx.glance.ColorFilter',
      'import androidx.glance.GlanceModifier',
      'import androidx.glance.Image',
      'import androidx.glance.ImageProvider',
      'import androidx.glance.appwidget.AndroidRemoteViews',
      'import androidx.glance.layout.Box',
      'import androidx.glance.layout.ContentScale',
      'import es.antonborri.home_widget.HomeWidgetAppearance',
    },
    composable: true,
    localeDependent: false,
  );

  const HWNativeHelper({
    this.swift,
    this.kotlin,
    Set<String>? kotlinImports,
    Set<String>? swiftImports,
    this.dependencies = const [],
    this.localeDependent = true,
    this.hourCycleDependent = false,
    this.composable = false,
  })  : _kotlinImports = kotlinImports,
        _swiftImports = swiftImports;

  /// Whether the Kotlin body is a composable, which is named like a type:
  /// [kotlinName].
  final bool composable;

  /// The name the Kotlin body declares and generated code calls it by: [name],
  /// capitalized for a [composable], which is how the code injecting a
  /// modifier into a call recognizes one.
  String get kotlinName =>
      composable ? '${name[0].toUpperCase()}${name.substring(1)}' : name;

  /// The iOS body, or null when the helper has no iOS counterpart.
  final String? swift;

  /// The Android body, or null when the helper has no Android counterpart.
  final String? kotlin;

  final Set<String>? _kotlinImports;

  final Set<String>? _swiftImports;

  /// The imports the Kotlin body's short type names stand for, and none at all
  /// for a helper Android does not have.
  @override
  Set<String> get kotlinImports =>
      kotlin == null ? const {} : _kotlinImports ?? const {};

  /// The frameworks the Swift body reaches beyond the ones a widget extension
  /// already imports (Foundation, SwiftUI and WidgetKit, and UIKit through
  /// them), and none at all for a helper iOS does not have.
  Set<String> get swiftImports =>
      swift == null ? const {} : _swiftImports ?? const {};

  /// The helpers these bodies call, which have to be emitted alongside them.
  final List<HWNativeHelper> dependencies;

  /// Whether what this helper produces changes with the device locale.
  ///
  /// A widget that uses one of these goes stale when the user switches language
  /// or region, so Android has to listen for `LOCALE_CHANGED` even if the widget
  /// shows no translated text. Reading a stored value back — parsing a date,
  /// resolving a zone id — does not depend on the locale. The default is `true`
  /// so a helper added later over-refreshes rather than showing stale text.
  final bool localeDependent;

  /// Whether what this helper produces changes with the device's 12-/24-hour
  /// setting.
  ///
  /// A widget that uses one of these goes stale when the user flips that
  /// setting, so Android has to listen for `TIME_SET`, the broadcast the system
  /// sends for it. Only a helper that leaves the hour cycle to the device
  /// depends on it; an explicit pattern spells its own out.
  final bool hourCycleDependent;

  /// Always empty: a helper is a function, not a view.
  @override
  Set<String> get swiftViewModifiers => const {};

  /// The Swift body, verbatim, or empty for a helper iOS does not have; both
  /// arguments are ignored.
  @override
  String toSwift(int indent, {required String dataExpr}) => swift ?? '';

  /// The Kotlin body, verbatim, or empty for a helper Android does not have;
  /// both arguments are ignored.
  @override
  String toKotlin(int indent, {required String dataExpr}) => kotlin ?? '';

  /// The types the Kotlin bodies declare, each named after the widget whose
  /// file declares it: two files of one package cannot both declare a class
  /// of one name, private or not.
  static const List<String> kotlinScopedTypes = ['HwGradientValue'];

  /// The Kotlin body as the file of the widget [scope] declares it, every one
  /// of [kotlinScopedTypes] renamed from `Hw<Name>` to `<scope><Name>`, the
  /// way the widget's data class is `<scope>Data`; null for a helper Android
  /// does not have.
  String? kotlinIn(String scope) {
    var body = kotlin;
    if (body == null) return null;
    for (final type in kotlinScopedTypes) {
      body = body!.replaceAll(
        RegExp('\\b$type\\b'),
        '$scope${type.substring(2)}',
      );
    }
    return body;
  }
}

final RegExp _nativeIsoDatePattern = RegExp(
  r'^(\d{4})-(\d{2})-(\d{2})T(\d{2}):(\d{2}):(\d{2})(?:\.\d+)?'
  r'(?:[Zz]|([+-])(\d{2})(?::?(\d{2}))?)?$',
);

/// Whether the generated `hwParseIsoDate` reads [iso] on both platforms;
/// mirrors [HWNativeHelper.hwParseIsoDate].
///
/// Narrower than [DateTime.tryParse]: `yyyy-MM-ddTHH:mm:ss` in full, an
/// optional `.` fraction, and an optional `Z` or `±hh`, `±hhmm`, `±hh:mm`
/// offset from `-13:00` to `+14:00`. A field out of range — a 30th of
/// February, an hour 24 — is not read, since only iOS rolls it over.
bool isNativeIsoDate(String iso) {
  final match = _nativeIsoDatePattern.firstMatch(iso);
  if (match == null) return false;

  final fields = [
    for (var group = 1; group <= 6; group++) int.parse(match.group(group)!),
  ];
  final [year, month, day, hour, minute, second] = fields;
  if (year < 1) return false;
  final date = DateTime.utc(year, month, day, hour, minute, second);
  final rolledOver = date.month != month ||
      date.day != day ||
      date.hour != hour ||
      date.minute != minute ||
      date.second != second;
  if (rolledOver) return false;

  final sign = match.group(7);
  if (sign == null) return true;
  final offsetMinutes = int.parse(match.group(9) ?? '0');
  final offset = int.parse(match.group(8)!) * 60 + offsetMinutes;
  return offsetMinutes < 60 && offset <= (sign == '+' ? 14 : 13) * 60;
}

/// The ones of [helpers] Android has a body for, in the order they come in.
///
/// What a generator reads its helper list through, so a helper only iOS
/// reaches for never lands in a Kotlin file as an empty function.
Iterable<HWNativeHelper> kotlinNativeHelpers(
  Iterable<HWNativeHelper> helpers,
) =>
    helpers.where((helper) => helper.kotlin != null);

/// The ones of [helpers] iOS has a body for, in the order they come in; the
/// counterpart of [kotlinNativeHelpers].
Iterable<HWNativeHelper> swiftNativeHelpers(
  Iterable<HWNativeHelper> helpers,
) =>
    helpers.where((helper) => helper.swift != null);
