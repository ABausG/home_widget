// GENERATED CODE - DO NOT MODIFY BY HAND

import Foundation
import home_widget

enum HomeWidgetGeneratedConfigurations {
  static func register() {
    if #available(iOS 17.0, *) {
      registerConfigurableWeatherHomeWidget()
    }
  }
}

// MARK: ConfigurableWeatherHomeWidget

extension HomeWidgetGeneratedConfigurations {
  @available(iOS 17.0, *)
  static func registerConfigurableWeatherHomeWidget() {
    HomeWidgetPlugin.addConfigurationLookup([
      "ConfigurableWeatherHomeWidget": ConfigurableWeatherHomeWidgetConfigurationIntent.self
    ])
  }
}

@available(iOS 17.0, *)
extension ConfigurableWeatherHomeWidgetConfigurationIntent: HomeWidgetConfigurationRepresentable {
  var homeWidgetConfiguration: [String: Any] {
    var hwConfiguration: [String: Any] = [:]
    if let value = (self.city?.id) { hwConfiguration["city"] = value }
    hwConfiguration["unit"] = self.unit.rawValue
    hwConfiguration["showFeelsLike"] = self.showFeelsLike
    if let value = (self.label.flatMap { $0.isEmpty ? nil : $0 }) {
      hwConfiguration["label"] = value
    }
    return hwConfiguration
  }
}
