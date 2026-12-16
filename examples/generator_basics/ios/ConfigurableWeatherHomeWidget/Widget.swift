// GENERATED CODE - DO NOT MODIFY BY HAND
//
// Placeholder SwiftUI widget.
//
// App Group ID used here: ConfigurableWeatherHomeWidgetFlavor.appGroupId

import AppIntents
import SwiftUI
import WidgetKit

struct Provider: TimelineProvider {
  func placeholder(in context: Context) -> ConfigurableWeatherHomeWidgetEntry {
    ConfigurableWeatherHomeWidgetEntry(date: Date(), configuration: .preview)
  }

  func getSnapshot(
    in context: Context, completion: @escaping (ConfigurableWeatherHomeWidgetEntry) -> Void
  ) {
    Self.snapshot(
      context.isPreview ? .preview : .defaults, isPreview: context.isPreview,
      completion: completion)
  }

  func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> Void) {
    Self.timeline(.defaults, completion: completion)
  }

  static func snapshot(
    _ configuration: ConfigurableWeatherConfiguration, isPreview: Bool,
    completion: @escaping (ConfigurableWeatherHomeWidgetEntry) -> Void
  ) {
    completion(ConfigurableWeatherHomeWidgetEntry(date: Date(), configuration: configuration))

  }

  static func timeline(
    _ configuration: ConfigurableWeatherConfiguration,
    completion: @escaping (Timeline<ConfigurableWeatherHomeWidgetEntry>) -> Void
  ) {
    let now = Date()
    var dates: Set<Date> = [now]
    dates.formUnion((configuration.city?.timedData ?? []).map { $0.date }.filter { $0 > now })
    let entries = dates.sorted().map { date in
      ConfigurableWeatherHomeWidgetEntry(
        date: date,
        configuration: ConfigurableWeatherConfiguration(configuration, at: date)
      )
    }
    completion(Timeline(entries: entries, policy: .atEnd))

  }
}

@available(iOS 17.0, *)
struct IntentProvider: AppIntentTimelineProvider {
  func placeholder(in context: Context) -> ConfigurableWeatherHomeWidgetEntry {
    Provider().placeholder(in: context)
  }

  func snapshot(
    for intent: ConfigurableWeatherHomeWidgetConfigurationIntent, in context: Context
  ) async -> ConfigurableWeatherHomeWidgetEntry {
    await withCheckedContinuation { continuation in
      Provider.snapshot(
        context.isPreview ? .preview : ConfigurableWeatherConfiguration(intent),
        isPreview: context.isPreview
      ) { continuation.resume(returning: $0) }
    }
  }

  func timeline(
    for intent: ConfigurableWeatherHomeWidgetConfigurationIntent, in context: Context
  ) async -> Timeline<ConfigurableWeatherHomeWidgetEntry> {
    await withCheckedContinuation { continuation in
      Provider.timeline(ConfigurableWeatherConfiguration(intent)) {
        continuation.resume(returning: $0)
      }
    }
  }
}

struct ConfigurableWeatherHomeWidgetEntry: TimelineEntry {
  let date: Date
  let configuration: ConfigurableWeatherConfiguration
}

struct ConfigurableWeatherHomeWidgetEntryView: View {
  var entry: Provider.Entry

  @Environment(\.widgetFamily) var widgetFamily

  var body: some View {
    let hwConfiguration = entry.configuration
    Group {
      if hwConfiguration.city != nil {
        switch widgetFamily {
        case .systemMedium:
          HStack(alignment: .top, spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
              if hwConfiguration.label != nil {
                Text((hwConfiguration.label ?? ""))
                  .font(.headline)
              } else {
                Text((hwConfiguration.city?.title ?? ""))
                  .font(.headline)
              }
              HStack(alignment: .center, spacing: 0) {
                Text(
                  hwChoice({
                    switch hwConfiguration.unit.rawValue {
                    case "celsius": return hwConfiguration.city?.temperature
                    case "fahrenheit": return hwConfiguration.city?.temperatureFahrenheit
                    default: return nil
                    }
                  }).map {
                    hwFormatDecimal(
                      NSNumber(value: $0), minFraction: nil, maxFraction: 0, grouping: true)
                  } ?? "")
                Text((["celsius": "°C", "fahrenheit": "°F"][hwConfiguration.unit.rawValue] ?? ""))
              }
              .padding(.top, 4.0)
              Text((hwConfiguration.city?.condition ?? ""))
                .font(.caption)
                .padding(.top, 4.0)
              Group {
                if hwConfiguration.showFeelsLike == true {
                  HStack(alignment: .center, spacing: 0) {
                    Text(
                      NSLocalizedString("home_widget_configurable_weather_t_c7edc19f", comment: "")
                    )
                    .font(.caption).foregroundColor(Color.secondary)
                    HStack(alignment: .center, spacing: 0) {
                      Text(
                        hwChoice({
                          switch hwConfiguration.unit.rawValue {
                          case "celsius": return hwConfiguration.city?.feelsLike
                          case "fahrenheit": return hwConfiguration.city?.feelsLikeFahrenheit
                          default: return nil
                          }
                        }).map {
                          hwFormatDecimal(
                            NSNumber(value: $0), minFraction: nil, maxFraction: 0, grouping: true)
                        } ?? ""
                      )
                      .font(.caption)
                      Text(
                        (["celsius": "°C", "fahrenheit": "°F"][hwConfiguration.unit.rawValue] ?? "")
                      )
                      .font(.caption)
                    }
                    .padding(.leading, 4.0)
                  }
                } else {

                }
              }
              .padding(.top, 4.0)
            }
            Spacer(minLength: 0)
            HStack(alignment: .center, spacing: 0) {
              if (hwConfiguration.city?.forecast ?? []).isEmpty {
                Text(NSLocalizedString("home_widget_configurable_weather_t_a7404231", comment: ""))
                  .font(.caption).foregroundColor(Color.secondary)
              } else {
                ForEach(
                  Array((hwConfiguration.city?.forecast ?? []).prefix(4).enumerated()), id: \.offset
                ) { hwIndex, hwItem in
                  VStack(alignment: .center, spacing: 0) {
                    Text(hwItem.time.map { hwFormatDateSkeleton($0, "j") } ?? "")
                      .font(.caption).foregroundColor(Color.secondary)
                    Text(
                      hwChoice({
                        switch hwConfiguration.unit.rawValue {
                        case "celsius": return hwItem.temperature
                        case "fahrenheit": return hwItem.temperatureFahrenheit
                        default: return nil
                        }
                      }).map {
                        hwFormatDecimal(
                          NSNumber(value: $0), minFraction: nil, maxFraction: 0, grouping: true)
                      } ?? ""
                    )
                    .font(.body)
                    .padding(.top, 2.0)
                  }
                  .padding(.leading, hwIndex > 0 ? 8.0 : 0)
                }
              }
            }
          }
        default:
          VStack(alignment: .leading, spacing: 0) {
            if hwConfiguration.label != nil {
              Text((hwConfiguration.label ?? ""))
                .font(.headline)
            } else {
              Text((hwConfiguration.city?.title ?? ""))
                .font(.headline)
            }
            HStack(alignment: .center, spacing: 0) {
              Text(
                hwChoice({
                  switch hwConfiguration.unit.rawValue {
                  case "celsius": return hwConfiguration.city?.temperature
                  case "fahrenheit": return hwConfiguration.city?.temperatureFahrenheit
                  default: return nil
                  }
                }).map {
                  hwFormatDecimal(
                    NSNumber(value: $0), minFraction: nil, maxFraction: 0, grouping: true)
                } ?? "")
              Text((["celsius": "°C", "fahrenheit": "°F"][hwConfiguration.unit.rawValue] ?? ""))
            }
            .padding(.top, 4.0)
            Text((hwConfiguration.city?.condition ?? ""))
              .font(.caption)
              .padding(.top, 4.0)
            Group {
              if hwConfiguration.showFeelsLike == true {
                HStack(alignment: .center, spacing: 0) {
                  Text(
                    NSLocalizedString("home_widget_configurable_weather_t_c7edc19f", comment: "")
                  )
                  .font(.caption).foregroundColor(Color.secondary)
                  HStack(alignment: .center, spacing: 0) {
                    Text(
                      hwChoice({
                        switch hwConfiguration.unit.rawValue {
                        case "celsius": return hwConfiguration.city?.feelsLike
                        case "fahrenheit": return hwConfiguration.city?.feelsLikeFahrenheit
                        default: return nil
                        }
                      }).map {
                        hwFormatDecimal(
                          NSNumber(value: $0), minFraction: nil, maxFraction: 0, grouping: true)
                      } ?? ""
                    )
                    .font(.caption)
                    Text(
                      (["celsius": "°C", "fahrenheit": "°F"][hwConfiguration.unit.rawValue] ?? "")
                    )
                    .font(.caption)
                  }
                  .padding(.leading, 4.0)
                }
              } else {

              }
            }
            .padding(.top, 4.0)
          }
        }
      } else {
        Text(NSLocalizedString("home_widget_configurable_weather_t_5167d3a4", comment: ""))
      }
    }
    .applyContainerBackground()
  }
}

struct ConfigurableWeatherHomeWidget: Widget {
  let kind: String = "ConfigurableWeatherHomeWidget"

  var body: some WidgetConfiguration {
    if #available(iOS 17.0, *) {
      return AppIntentConfiguration(
        kind: kind, intent: ConfigurableWeatherHomeWidgetConfigurationIntent.self,
        provider: IntentProvider()
      ) { entry in
        ConfigurableWeatherHomeWidgetEntryView(entry: entry)
      }
      .configurationDisplayName(
        NSLocalizedString("home_widget_configurable_weather_label", comment: "")
      )
      .description(NSLocalizedString("home_widget_configurable_weather_description", comment: ""))
      .supportedFamilies([.systemSmall, .systemMedium])
      .hwPromptsForUserConfiguration()
    } else {
      return StaticConfiguration(kind: kind, provider: Provider()) { entry in
        ConfigurableWeatherHomeWidgetEntryView(entry: entry)
      }
      .configurationDisplayName(
        NSLocalizedString("home_widget_configurable_weather_label", comment: "")
      )
      .description(NSLocalizedString("home_widget_configurable_weather_description", comment: ""))
      .supportedFamilies([.systemSmall, .systemMedium])
    }
  }
}

extension View {
  @ViewBuilder
  func applyContainerBackground() -> some View {
    if #available(iOSApplicationExtension 17.0, *) {
      self.containerBackground(.fill.tertiary, for: .widget)
    } else if #available(iOSApplicationExtension 15.0, *) {
      self.background()
    } else {
      self
    }
  }
}

extension WidgetConfiguration {
  func hwPromptsForUserConfiguration() -> some WidgetConfiguration {
    if #available(iOS 18.0, *) {
      return self.promptsForUserConfiguration()
    } else {
      return self
    }
  }
}

struct ConfigurableWeatherCityRecord {
  let id: String
  let title: String
  let subtitle: String?
  let temperature: Double?
  let temperatureFahrenheit: Double?
  let feelsLike: Double?
  let feelsLikeFahrenheit: Double?
  let forecast: [ConfigurableWeatherCityForecastItem]
  let condition: String?
  let timedData: [(date: Date, values: ConfigurableWeatherCityTimedData)]

  static let preview = ConfigurableWeatherCityRecord(
    id: "", title: "Berlin", subtitle: nil, temperature: 21.0, temperatureFahrenheit: 70.0,
    feelsLike: 19.0, feelsLikeFahrenheit: 66.0,
    forecast: ConfigurableWeatherCityForecastItem.previewItems, condition: "Sunny",
    timedData: [(date: .distantPast, values: ConfigurableWeatherCityTimedData(condition: "Sunny"))])

  static func all() -> [ConfigurableWeatherCityRecord] {
    let defaults = UserDefaults(suiteName: ConfigurableWeatherHomeWidgetFlavor.appGroupId)
    guard
      let path = defaults?.string(
        forKey: "home_widget.ConfigurableWeather.configuration.entities.city"),
      let data = FileManager.default.contents(atPath: path),
      let items = (try? JSONSerialization.jsonObject(with: data)) as? [[String: Any]]
    else { return [] }
    return items.compactMap(fromJson)
  }

  static func fromJson(_ values: [String: Any]) -> ConfigurableWeatherCityRecord? {
    guard let id = values["id"] as? String, let title = values["title"] as? String else {
      return nil
    }
    let timedData = ConfigurableWeatherCityTimedData.entries(values["timedData"])
    let active =
      ConfigurableWeatherCityTimedData.active(timedData, at: Date())
      ?? ConfigurableWeatherCityTimedData.fromJson([:])
    return ConfigurableWeatherCityRecord(
      id: id,
      title: title,
      subtitle: values["subtitle"] as? String,
      temperature: values["temperature"] as? Double,
      temperatureFahrenheit: values["temperatureFahrenheit"] as? Double,
      feelsLike: values["feelsLike"] as? Double,
      feelsLikeFahrenheit: values["feelsLikeFahrenheit"] as? Double,
      forecast: ConfigurableWeatherCityForecastItem.fromJsonArray(values["forecast"]) ?? [],
      condition: active.condition,
      timedData: timedData
    )
  }

  static func resolve(_ id: String?, in all: [ConfigurableWeatherCityRecord])
    -> ConfigurableWeatherCityRecord?
  {
    all.first { $0.id == id } ?? all.first
  }
}

extension ConfigurableWeatherCityRecord {
  init(_ record: ConfigurableWeatherCityRecord, at date: Date) {
    let active =
      ConfigurableWeatherCityTimedData.active(record.timedData, at: date)
      ?? ConfigurableWeatherCityTimedData.fromJson([:])
    self.init(
      id: record.id,
      title: record.title,
      subtitle: record.subtitle,
      temperature: record.temperature,
      temperatureFahrenheit: record.temperatureFahrenheit,
      feelsLike: record.feelsLike,
      feelsLikeFahrenheit: record.feelsLikeFahrenheit,
      forecast: record.forecast,
      condition: active.condition,
      timedData: record.timedData
    )
  }
}

struct ConfigurableWeatherCityTimedData {
  let condition: String?

  static func entries(_ value: Any?) -> [(date: Date, values: ConfigurableWeatherCityTimedData)] {
    guard let json = value as? [String: Any] else { return [] }
    var entries: [(date: Date, values: ConfigurableWeatherCityTimedData)] = []
    for (key, value) in json {
      guard let millis = Double(key), let values = value as? [String: Any] else { continue }
      entries.append((date: Date(timeIntervalSince1970: millis / 1000), values: fromJson(values)))
    }
    return entries.sorted { $0.date < $1.date }
  }

  static func active(
    _ entries: [(date: Date, values: ConfigurableWeatherCityTimedData)], at date: Date
  ) -> ConfigurableWeatherCityTimedData? {
    entries.last { $0.date <= date }?.values
  }

  static func fromJson(_ values: [String: Any]) -> ConfigurableWeatherCityTimedData {
    ConfigurableWeatherCityTimedData(
      condition: (values["condition"] as? String) ?? ""
    )
  }
}

struct ConfigurableWeatherCityForecastItem {
  let time: Date?
  let temperature: Double?
  let temperatureFahrenheit: Double?

  static let previewItems: [ConfigurableWeatherCityForecastItem] = [
    ConfigurableWeatherCityForecastItem(
      time: hwParseIsoDate("2026-09-21T13:00:00Z"), temperature: 22.0, temperatureFahrenheit: 72.0),
    ConfigurableWeatherCityForecastItem(
      time: hwParseIsoDate("2026-09-21T14:00:00Z"), temperature: 23.0, temperatureFahrenheit: 73.0),
    ConfigurableWeatherCityForecastItem(
      time: hwParseIsoDate("2026-09-21T15:00:00Z"), temperature: 21.0, temperatureFahrenheit: 70.0),
    ConfigurableWeatherCityForecastItem(
      time: hwParseIsoDate("2026-09-21T16:00:00Z"), temperature: 19.0, temperatureFahrenheit: 66.0),
  ]

  static func fromPath(_ path: String?) -> [ConfigurableWeatherCityForecastItem]? {
    guard let path else { return nil }
    guard FileManager.default.fileExists(atPath: path) else { return nil }
    do {
      let data = try Data(contentsOf: URL(fileURLWithPath: path))
      let json = try JSONSerialization.jsonObject(with: data)
      return fromJsonArray(json)
    } catch {
      return nil
    }
  }

  static func fromJsonArray(_ value: Any?) -> [ConfigurableWeatherCityForecastItem]? {
    guard let items = value as? [Any] else { return nil }
    return items.map { fromJson($0 as? [String: Any]) }
  }

  static func fromJson(_ json: [String: Any]?) -> ConfigurableWeatherCityForecastItem {
    let values = json ?? [:]
    return ConfigurableWeatherCityForecastItem(
      time: hwParseIsoDate((values["time"] as? String) ?? ""),
      temperature: values["temperature"] as? Double,
      temperatureFahrenheit: values["temperatureFahrenheit"] as? Double,
    )
  }
}

struct ConfigurableWeatherConfiguration {
  let city: ConfigurableWeatherCityRecord?
  let unit: ConfigurableWeatherUnit
  let showFeelsLike: Bool
  let label: String?

  static var defaults: ConfigurableWeatherConfiguration {
    ConfigurableWeatherConfiguration(
      city: ConfigurableWeatherCityRecord.resolve(nil, in: ConfigurableWeatherCityRecord.all()),
      unit: .celsius,
      showFeelsLike: false,
      label: nil
    )
  }

  static var preview: ConfigurableWeatherConfiguration {
    ConfigurableWeatherConfiguration(
      city: ConfigurableWeatherCityRecord.resolve(nil, in: ConfigurableWeatherCityRecord.all())
        ?? ConfigurableWeatherCityRecord.preview,
      unit: .celsius,
      showFeelsLike: false,
      label: nil
    )
  }
}

@available(iOS 17.0, *)
extension ConfigurableWeatherConfiguration {
  init(_ intent: ConfigurableWeatherHomeWidgetConfigurationIntent) {
    self.init(
      city: ConfigurableWeatherCityRecord.resolve(
        intent.city?.id, in: ConfigurableWeatherCityRecord.all()),
      unit: intent.unit,
      showFeelsLike: intent.showFeelsLike,
      label: intent.label.flatMap { $0.isEmpty ? nil : $0 }
    )
  }
}

extension ConfigurableWeatherConfiguration {
  init(_ configuration: ConfigurableWeatherConfiguration, at date: Date) {
    self.init(
      city: configuration.city.map { ConfigurableWeatherCityRecord($0, at: date) },
      unit: configuration.unit,
      showFeelsLike: configuration.showFeelsLike,
      label: configuration.label
    )
  }
}

func hwChoice<T>(_ pick: () -> T?) -> T? {
  return pick()
}

func hwFormatLocale() -> Locale {
  return Locale.current
}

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
}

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
}

func hwResolveTimeZone(_ id: String?) -> TimeZone {
  return id.flatMap { $0.isEmpty ? nil : TimeZone(identifier: $0) } ?? TimeZone.current
}

func hwFormatDateSkeleton(_ date: Date, _ skeleton: String, timeZone: String? = nil) -> String {
  let locale = hwFormatLocale()
  let formatter = DateFormatter()
  formatter.locale = locale
  formatter.timeZone = hwResolveTimeZone(timeZone)
  formatter.dateFormat =
    DateFormatter.dateFormat(fromTemplate: skeleton, options: 0, locale: locale) ?? skeleton
  return formatter.string(from: date)
}
