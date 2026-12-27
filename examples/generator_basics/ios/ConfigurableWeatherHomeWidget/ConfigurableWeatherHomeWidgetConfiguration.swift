// GENERATED CODE - DO NOT MODIFY BY HAND

import AppIntents
import Foundation

enum ConfigurableWeatherHomeWidgetFlavor {
  static let appGroupId = "group.es.antonborri.generatorBasics"
}

struct ConfigurableWeatherCityHeader {
  let id: String
  let title: String
  let subtitle: String?

  static func all() -> [ConfigurableWeatherCityHeader] {
    let defaults = UserDefaults(suiteName: ConfigurableWeatherHomeWidgetFlavor.appGroupId)
    guard
      let path = defaults?.string(
        forKey: "home_widget.ConfigurableWeather.configuration.entities.city"),
      let data = FileManager.default.contents(atPath: path),
      let items = (try? JSONSerialization.jsonObject(with: data)) as? [[String: Any]]
    else { return [] }
    return items.compactMap { item in
      guard let id = item["id"] as? String, let title = item["title"] as? String else {
        return nil
      }
      return ConfigurableWeatherCityHeader(
        id: id, title: title, subtitle: item["subtitle"] as? String)
    }
  }
}

@available(iOS 17.0, *)
extension ConfigurableWeatherCityHeader {
  var entity: ConfigurableWeatherCityEntity {
    ConfigurableWeatherCityEntity(id: id, title: title, subtitle: subtitle)
  }
}

@available(iOS 17.0, *)
struct ConfigurableWeatherCityEntity: AppEntity {
  let id: String
  let title: String
  let subtitle: String?

  static let typeDisplayRepresentation: TypeDisplayRepresentation = TypeDisplayRepresentation(
    name: LocalizedStringResource("City", table: "ConfigurableWeatherConfiguration"))
  static let defaultQuery = ConfigurableWeatherCityQuery()

  var displayRepresentation: DisplayRepresentation {
    if let subtitle {
      return DisplayRepresentation(title: "\(title)", subtitle: "\(subtitle)")
    }
    return DisplayRepresentation(title: "\(title)")
  }
}

@available(iOS 17.0, *)
struct ConfigurableWeatherCityQuery: EntityStringQuery {
  func entities(for identifiers: [String]) async throws -> [ConfigurableWeatherCityEntity] {
    ConfigurableWeatherCityHeader.all().filter { identifiers.contains($0.id) }.map(\.entity)
  }

  func suggestedEntities() async throws -> [ConfigurableWeatherCityEntity] {
    ConfigurableWeatherCityHeader.all().map(\.entity)
  }

  func entities(matching string: String) async throws -> [ConfigurableWeatherCityEntity] {
    let query = string.trimmingCharacters(in: .whitespacesAndNewlines)
    let all = ConfigurableWeatherCityHeader.all()
    guard !query.isEmpty else { return all.map(\.entity) }
    return
      all
      .filter {
        $0.title.localizedStandardContains(query)
          || ($0.subtitle?.localizedStandardContains(query) ?? false)
      }
      .map(\.entity)
  }
}

enum ConfigurableWeatherUnit: String, CaseIterable {
  case celsius
  case fahrenheit
}

@available(iOS 17.0, *)
extension ConfigurableWeatherUnit: AppEnum {
  static let typeDisplayRepresentation: TypeDisplayRepresentation = TypeDisplayRepresentation(
    name: LocalizedStringResource("Unit", table: "ConfigurableWeatherConfiguration"))
  static let caseDisplayRepresentations: [ConfigurableWeatherUnit: DisplayRepresentation] = [
    .celsius: "°C",
    .fahrenheit: "°F",
  ]
}

@available(iOS 17.0, *)
struct ConfigurableWeatherHomeWidgetConfigurationIntent: WidgetConfigurationIntent {
  static let title: LocalizedStringResource = "Configurable Weather"
  static let isDiscoverable: Bool = false

  @Parameter(title: LocalizedStringResource("City", table: "ConfigurableWeatherConfiguration"))
  var city: ConfigurableWeatherCityEntity?

  @Parameter(
    title: LocalizedStringResource("Unit", table: "ConfigurableWeatherConfiguration"),
    default: ConfigurableWeatherUnit.celsius) var unit: ConfigurableWeatherUnit

  @Parameter(
    title: LocalizedStringResource(
      "Show \"feels like\"", table: "ConfigurableWeatherConfiguration"), default: false)
  var showFeelsLike: Bool

  @Parameter(title: LocalizedStringResource("Label", table: "ConfigurableWeatherConfiguration"))
  var label: String?

  init() {}
}
