# Change Log

All notable changes to this project will be documented in this file.
See [Conventional Commits](https://conventionalcommits.org) for commit guidelines.

## 2026-12-14

### Changes

---

Packages with breaking changes:

 - [`home_widget` - `v0.11.0`](#home_widget---v0110)
 - [`home_widget_cli` - `v0.5.0`](#home_widget_cli---v050)
 - [`home_widget_generator` - `v0.5.0`](#home_widget_generator---v050)

Packages with other changes:

 - There are no other changes in this release.

---

#### `home_widget` - `v0.11.0`

 - **FIX**: Report Android widget launches correctly after the app was killed ([#510](https://github.com/abausg/home_widget/issues/510)). ([2d175a0a](https://github.com/abausg/home_widget/commit/2d175a0a206d96577986b97940914186e1cd584a))
 - **FIX**: Prevent WorkManager APPEND chain poisoning in background worker ([#404](https://github.com/abausg/home_widget/issues/404)). ([635f001d](https://github.com/abausg/home_widget/commit/635f001d8e1287739f00dba4c7ff823a73d1f3a3))
 - **FEAT**: Add keyed interactivity callbacks ([#488](https://github.com/abausg/home_widget/issues/488)). ([a3d94dae](https://github.com/abausg/home_widget/commit/a3d94daec0a061694966cf7275c1414791fb5e6c))
 - **FEAT**: Add HomeWidget.initialLaunch and HomeWidget.launches ([#487](https://github.com/abausg/home_widget/issues/487)). ([42979421](https://github.com/abausg/home_widget/commit/42979421769540f64b643c70bfed169c2fbce020))
 - **BREAKING** **FEAT**: Add runtime colors and appearance-aware data to generated widgets ([#508](https://github.com/abausg/home_widget/issues/508)). ([beced39f](https://github.com/abausg/home_widget/commit/beced39fc10d772250edabde681d186e9de480e0))

#### `home_widget_cli` - `v0.5.0`

 - **FIX**: Draw Android icons at their size inside paddings and sized boxes ([#511](https://github.com/abausg/home_widget/issues/511)). ([61664bdb](https://github.com/abausg/home_widget/commit/61664bdb5ac97c9ec5314b3b0a6a4d0e9369ebb5))
 - **FIX**: Make `dart run home_widget_cli` run the CLI ([#504](https://github.com/abausg/home_widget/issues/504)). ([dda177f8](https://github.com/abausg/home_widget/commit/dda177f841edf4733d21e25e52eba8463243b871))
 - **FIX**(cli): Read useGlanceTheme from the Android annotation config ([#495](https://github.com/abausg/home_widget/issues/495)). ([447de64a](https://github.com/abausg/home_widget/commit/447de64ab248f96e94100fe58572167a6fc54936))
 - **FIX**: Follow the 24-hour setting in date skeletons on Android ([#480](https://github.com/abausg/home_widget/issues/480)). ([cbf0f828](https://github.com/abausg/home_widget/commit/cbf0f828ebf3309bb874db6d239e30f4a0f797b8))
 - **FEAT**(cli): Support HWLinks sharing an id and url ([#506](https://github.com/abausg/home_widget/issues/506)). ([eeced909](https://github.com/abausg/home_widget/commit/eeced909851145ed4483f691fdb3eaefa33cfa6b))
 - **FEAT**: Let HWButtons share an id and send different data ([#505](https://github.com/abausg/home_widget/issues/505)). ([be9a0edc](https://github.com/abausg/home_widget/commit/be9a0edc74204e5555e81bb6048a5c58c5854373))
 - **FEAT**: Add HWButton for generated widgets that run Dart code on a tap ([#490](https://github.com/abausg/home_widget/issues/490)). ([10040db8](https://github.com/abausg/home_widget/commit/10040db8857c77f9761e3befceb875b8b690d729))
 - **BREAKING** **FEAT**: Add runtime colors and appearance-aware data to generated widgets ([#508](https://github.com/abausg/home_widget/issues/508)). ([beced39f](https://github.com/abausg/home_widget/commit/beced39fc10d772250edabde681d186e9de480e0))
 - **BREAKING** **FEAT**: Add HWLink, HWPayload and typed launches to generated widgets ([#489](https://github.com/abausg/home_widget/issues/489)). ([b68cb7c6](https://github.com/abausg/home_widget/commit/b68cb7c6a3e718599d0f01a1b21079f94d3628e1))
 - **BREAKING** **FEAT**: Move fixed values from widget constructors to data types ([#474](https://github.com/abausg/home_widget/issues/474)). ([3a3a7770](https://github.com/abausg/home_widget/commit/3a3a77709d0c82191a78e54cb68230e85c1bd157))

#### `home_widget_generator` - `v0.5.0`

 - **FIX**: Draw Android icons at their size inside paddings and sized boxes ([#511](https://github.com/abausg/home_widget/issues/511)). ([61664bdb](https://github.com/abausg/home_widget/commit/61664bdb5ac97c9ec5314b3b0a6a4d0e9369ebb5))
 - **FIX**: Follow the 24-hour setting in date skeletons on Android ([#480](https://github.com/abausg/home_widget/issues/480)). ([cbf0f828](https://github.com/abausg/home_widget/commit/cbf0f828ebf3309bb874db6d239e30f4a0f797b8))
 - **FEAT**(cli): Support HWLinks sharing an id and url ([#506](https://github.com/abausg/home_widget/issues/506)). ([eeced909](https://github.com/abausg/home_widget/commit/eeced909851145ed4483f691fdb3eaefa33cfa6b))
 - **FEAT**: Add HWButton for generated widgets that run Dart code on a tap ([#490](https://github.com/abausg/home_widget/issues/490)). ([10040db8](https://github.com/abausg/home_widget/commit/10040db8857c77f9761e3befceb875b8b690d729))
 - **BREAKING** **FEAT**: Add runtime colors and appearance-aware data to generated widgets ([#508](https://github.com/abausg/home_widget/issues/508)). ([beced39f](https://github.com/abausg/home_widget/commit/beced39fc10d772250edabde681d186e9de480e0))
 - **BREAKING** **FEAT**: Add HWLink, HWPayload and typed launches to generated widgets ([#489](https://github.com/abausg/home_widget/issues/489)). ([b68cb7c6](https://github.com/abausg/home_widget/commit/b68cb7c6a3e718599d0f01a1b21079f94d3628e1))
 - **BREAKING** **FEAT**: Move fixed values from widget constructors to data types ([#474](https://github.com/abausg/home_widget/issues/474)). ([3a3a7770](https://github.com/abausg/home_widget/commit/3a3a77709d0c82191a78e54cb68230e85c1bd157))


## 2026-10-05

### Changes

---

Packages with breaking changes:

 - There are no breaking changes in this release.

Packages with other changes:

 - [`home_widget_generator` - `v0.4.0+1`](#home_widget_generator---v0401)
 - [`home_widget_cli` - `v0.4.0+1`](#home_widget_cli---v0401)

Packages with dependency updates only:

> Packages listed below depend on other packages in this workspace that have had changes. Their versions have been incremented to bump the minimum dependency versions of the packages they depend upon in this project.

 - `home_widget_cli` - `v0.4.0+1`

---

#### `home_widget_generator` - `v0.4.0+1`

 - **FIX**: Make images fill a sized box or expanding stack on Android ([#475](https://github.com/abausg/home_widget/issues/475)). ([cf76cd07](https://github.com/abausg/home_widget/commit/cf76cd07aad7cc9d468a64465f98d85f319b5a10))


## 2026-10-02

### Changes

---

Packages with breaking changes:

 - [`home_widget_cli` - `v0.4.0`](#home_widget_cli---v040)
 - [`home_widget_generator` - `v0.4.0`](#home_widget_generator---v040)

Packages with other changes:

 - There are no other changes in this release.

---

#### `home_widget_cli` - `v0.4.0`

 - **BREAKING** **FEAT**: Sync the iOS widget extension version with the app ([#472](https://github.com/abausg/home_widget/issues/472)). ([89173001](https://github.com/abausg/home_widget/commit/89173001c92b7162a1c65f0f5b84f984809d3624))
 - **BREAKING** **FEAT**: Mirror the app's signing setup on the iOS widget extension ([#471](https://github.com/abausg/home_widget/issues/471)). ([aae149a6](https://github.com/abausg/home_widget/commit/aae149a670a4e5d9f4930d22e99a4777c0b8e7f6))

#### `home_widget_generator` - `v0.4.0`

 - **BREAKING** **FEAT**: Mirror the app's signing setup on the iOS widget extension ([#471](https://github.com/abausg/home_widget/issues/471)). ([aae149a6](https://github.com/abausg/home_widget/commit/aae149a670a4e5d9f4930d22e99a4777c0b8e7f6))


## 2026-09-29

### Changes

---

Packages with breaking changes:

 - [`home_widget_cli` - `v0.3.0`](#home_widget_cli---v030)
 - [`home_widget_generator` - `v0.3.0`](#home_widget_generator---v030)

Packages with other changes:

 - There are no other changes in this release.

---

#### `home_widget_cli` - `v0.3.0`

 - **BREAKING** **FIX**: Keep flavored iOS widgets out of undeclared flavors ([#469](https://github.com/abausg/home_widget/issues/469)). ([7e59f908](https://github.com/abausg/home_widget/commit/7e59f9089d6da1bb9078f6a5824a6f3150b3495e))

#### `home_widget_generator` - `v0.3.0`

 - **BREAKING** **FEAT**: Make decorations fill sized boxes and add HWBorderRadius ([#468](https://github.com/abausg/home_widget/issues/468)). ([0f569ba7](https://github.com/abausg/home_widget/commit/0f569ba741ac3f7438a4d3902d52d62e912d8abe))


## 2026-09-23

### Changes

---

Packages with breaking changes:

 - [`home_widget_cli` - `v0.2.0`](#home_widget_cli---v020)
 - [`home_widget_generator` - `v0.2.0`](#home_widget_generator---v020)

Packages with other changes:

 - There are no other changes in this release.

---

#### `home_widget_cli` - `v0.2.0`

 - **FIX**: Handle more Xcodeproject setups ([#460](https://github.com/abausg/home_widget/issues/460)). ([4db6b2eb](https://github.com/abausg/home_widget/commit/4db6b2ebd10437c6f091c047e0677af6792aa46e))
 - **FEAT**: Add androidFont to HWTextStyle to choose the Android font ([#462](https://github.com/abausg/home_widget/issues/462)). ([5d72e0a6](https://github.com/abausg/home_widget/commit/5d72e0a6efc71061f5dac30b513fb4c838c5c082))
 - **BREAKING** **FEAT**: Add HWStack and HWAlign with HWAlignment ([#466](https://github.com/abausg/home_widget/issues/466)). ([7cb28823](https://github.com/abausg/home_widget/commit/7cb28823d7a27216419d5258269a68c88fe596e2))
 - **BREAKING** **FEAT**: Add androidSizeRanges to HWSizeAdaptive ([#465](https://github.com/abausg/home_widget/issues/465)). ([e20d97d2](https://github.com/abausg/home_widget/commit/e20d97d2cc8769b318a35c704b2d2e5ccc223e80))
 - **BREAKING** **FEAT**: Add HWSizedBox and remove HWFill ([#464](https://github.com/abausg/home_widget/issues/464)). ([70c64bde](https://github.com/abausg/home_widget/commit/70c64bde85a89afb17c1976d6dab9626ebee2f1e))
 - **BREAKING** **FEAT**: Add list builders, spacing and Glance stack layout for HWColumn/HWRow ([#463](https://github.com/abausg/home_widget/issues/463)). ([2bea2d82](https://github.com/abausg/home_widget/commit/2bea2d82ec1e5766e935fc249294a015096a486e))

#### `home_widget_generator` - `v0.2.0`

 - **FEAT**: Add androidFont to HWTextStyle to choose the Android font ([#462](https://github.com/abausg/home_widget/issues/462)). ([5d72e0a6](https://github.com/abausg/home_widget/commit/5d72e0a6efc71061f5dac30b513fb4c838c5c082))
 - **BREAKING** **FEAT**: Add HWStack and HWAlign with HWAlignment ([#466](https://github.com/abausg/home_widget/issues/466)). ([7cb28823](https://github.com/abausg/home_widget/commit/7cb28823d7a27216419d5258269a68c88fe596e2))
 - **BREAKING** **FEAT**: Add androidSizeRanges to HWSizeAdaptive ([#465](https://github.com/abausg/home_widget/issues/465)). ([e20d97d2](https://github.com/abausg/home_widget/commit/e20d97d2cc8769b318a35c704b2d2e5ccc223e80))
 - **BREAKING** **FEAT**: Add HWSizedBox and remove HWFill ([#464](https://github.com/abausg/home_widget/issues/464)). ([70c64bde](https://github.com/abausg/home_widget/commit/70c64bde85a89afb17c1976d6dab9626ebee2f1e))
 - **BREAKING** **FEAT**: Add list builders, spacing and Glance stack layout for HWColumn/HWRow ([#463](https://github.com/abausg/home_widget/issues/463)). ([2bea2d82](https://github.com/abausg/home_widget/commit/2bea2d82ec1e5766e935fc249294a015096a486e))


## 2026-09-17

### Changes

---

Packages with breaking changes:

 - [`home_widget` - `v0.10.0`](#home_widget---v0100)
 - [`home_widget_cli` - `v0.1.0`](#home_widget_cli---v010)
 - [`home_widget_generator` - `v0.1.0`](#home_widget_generator---v010)

Packages with other changes:

 - There are no other changes in this release.

---

#### `home_widget` - `v0.10.0`

 - **FIX**: Handle Dart null values in method-channel arguments (iOS) ([#450](https://github.com/abausg/home_widget/issues/450)). ([31c93d62](https://github.com/abausg/home_widget/commit/31c93d622d69e6964cdc2a3896755ea6b13ce4b5))
 - **FEAT**: Support Baseline Alignment in Rows and handle Custom Font Alignment ([#456](https://github.com/abausg/home_widget/issues/456)). ([4a5c696d](https://github.com/abausg/home_widget/commit/4a5c696d9616a7a2cbe275a92ba9b0601dda26c4))
 - **BREAKING** **FEAT**: Support Custom Fonts and Icons ([#452](https://github.com/abausg/home_widget/issues/452)). ([ebc5ce0a](https://github.com/abausg/home_widget/commit/ebc5ce0a8f60c42531f64e61a12d27397c54b35b))
 - **BREAKING** **FEAT**: Support Widget Previews ([#448](https://github.com/abausg/home_widget/issues/448)). ([a7fe969e](https://github.com/abausg/home_widget/commit/a7fe969ef3503c42a591706a7584c03c19fbb46e))

#### `home_widget_cli` - `v0.1.0`

 - **FEAT**: Support Baseline Alignment in Rows and handle Custom Font Alignment ([#456](https://github.com/abausg/home_widget/issues/456)). ([4a5c696d](https://github.com/abausg/home_widget/commit/4a5c696d9616a7a2cbe275a92ba9b0601dda26c4))
 - **FEAT**: Add new HWAdaptiveSize builder ([#453](https://github.com/abausg/home_widget/issues/453)). ([7ca46499](https://github.com/abausg/home_widget/commit/7ca464994844e30352621f8b02d44ffb2a43dd9c))
 - **FEAT**: Request Pin and Get Install Status ([#447](https://github.com/abausg/home_widget/issues/447)). ([99fbf5dd](https://github.com/abausg/home_widget/commit/99fbf5dd8fffd84d1795492335cf0fd3b86b4f74))
 - **FEAT**: Add support for Flavor aware Generation ([#446](https://github.com/abausg/home_widget/issues/446)). ([66560cb5](https://github.com/abausg/home_widget/commit/66560cb54bd9151483dbda87ab9474a582ff9cb4))
 - **FEAT**: Support for Number, Currency and Date formatting ([#445](https://github.com/abausg/home_widget/issues/445)). ([60d996e9](https://github.com/abausg/home_widget/commit/60d996e9f24bca4c3ebb2cd09357d38cd744a2c2))
 - **BREAKING** **REFACTOR**: Simplify writing of helpers ([#451](https://github.com/abausg/home_widget/issues/451)). ([ef6428fc](https://github.com/abausg/home_widget/commit/ef6428fc899510172efcba9947b36e2c7dc1176c))
 - **BREAKING** **FEAT**: Support Custom Fonts and Icons ([#452](https://github.com/abausg/home_widget/issues/452)). ([ebc5ce0a](https://github.com/abausg/home_widget/commit/ebc5ce0a8f60c42531f64e61a12d27397c54b35b))
 - **BREAKING** **FEAT**: Support Widget Previews ([#448](https://github.com/abausg/home_widget/issues/448)). ([a7fe969e](https://github.com/abausg/home_widget/commit/a7fe969ef3503c42a591706a7584c03c19fbb46e))

#### `home_widget_generator` - `v0.1.0`

 - **FEAT**: Support Baseline Alignment in Rows and handle Custom Font Alignment ([#456](https://github.com/abausg/home_widget/issues/456)). ([4a5c696d](https://github.com/abausg/home_widget/commit/4a5c696d9616a7a2cbe275a92ba9b0601dda26c4))
 - **FEAT**: Add new HWAdaptiveSize builder ([#453](https://github.com/abausg/home_widget/issues/453)). ([7ca46499](https://github.com/abausg/home_widget/commit/7ca464994844e30352621f8b02d44ffb2a43dd9c))
 - **FEAT**: Add support for Flavor aware Generation ([#446](https://github.com/abausg/home_widget/issues/446)). ([66560cb5](https://github.com/abausg/home_widget/commit/66560cb54bd9151483dbda87ab9474a582ff9cb4))
 - **FEAT**: Support for Number, Currency and Date formatting ([#445](https://github.com/abausg/home_widget/issues/445)). ([60d996e9](https://github.com/abausg/home_widget/commit/60d996e9f24bca4c3ebb2cd09357d38cd744a2c2))
 - **BREAKING** **REFACTOR**: Simplify writing of helpers ([#451](https://github.com/abausg/home_widget/issues/451)). ([ef6428fc](https://github.com/abausg/home_widget/commit/ef6428fc899510172efcba9947b36e2c7dc1176c))
 - **BREAKING** **FEAT**: Support Custom Fonts and Icons ([#452](https://github.com/abausg/home_widget/issues/452)). ([ebc5ce0a](https://github.com/abausg/home_widget/commit/ebc5ce0a8f60c42531f64e61a12d27397c54b35b))
 - **BREAKING** **FEAT**: Support Widget Previews ([#448](https://github.com/abausg/home_widget/issues/448)). ([a7fe969e](https://github.com/abausg/home_widget/commit/a7fe969ef3503c42a591706a7584c03c19fbb46e))


## 2026-09-03

### Changes

---

Packages with breaking changes:

 - There are no breaking changes in this release.

Packages with other changes:

 - [`home_widget` - `v0.9.4`](#home_widget---v094)
 - [`home_widget_cli` - `v0.0.2`](#home_widget_cli---v002)
 - [`home_widget_generator` - `v0.0.2`](#home_widget_generator---v002)

---

#### `home_widget` - `v0.9.4`

 - **FEAT**: Add support for opening Widgets on Click from Generated Widgets ([#442](https://github.com/abausg/home_widget/issues/442)). ([7e9e2102](https://github.com/abausg/home_widget/commit/7e9e21026b4b7c49b7eda617ee871f8faeb681ff))
 - **FEAT**: Add Time-Based Widget Content ([#440](https://github.com/abausg/home_widget/issues/440)). ([70b27061](https://github.com/abausg/home_widget/commit/70b2706118cf8667c772ee1fcb04af51951721ae))
 - **FEAT**: Add support for Localized Text ([#439](https://github.com/abausg/home_widget/issues/439)). ([a121e474](https://github.com/abausg/home_widget/commit/a121e474a43e19cfa8e896a876449561eb9e6a4c))
 - **FEAT**: Add Packages for home_widget_cli and home_widget_generator ([#428](https://github.com/abausg/home_widget/issues/428)). ([05569013](https://github.com/abausg/home_widget/commit/055690135d326278bf91278c8250620c03c251ae))

#### `home_widget_cli` - `v0.0.2`

 - **FEAT**: Add support for opening Widgets on Click from Generated Widgets ([#442](https://github.com/abausg/home_widget/issues/442)). ([7e9e2102](https://github.com/abausg/home_widget/commit/7e9e21026b4b7c49b7eda617ee871f8faeb681ff))
 - **FEAT**: Support Images in generated widgets ([#441](https://github.com/abausg/home_widget/issues/441)). ([8932b7c1](https://github.com/abausg/home_widget/commit/8932b7c1ed459a41d46e7dbcb034481f3d0a1ee1))
 - **FEAT**: Add Time-Based Widget Content ([#440](https://github.com/abausg/home_widget/issues/440)). ([70b27061](https://github.com/abausg/home_widget/commit/70b2706118cf8667c772ee1fcb04af51951721ae))
 - **FEAT**: Add support for Localized Text ([#439](https://github.com/abausg/home_widget/issues/439)). ([a121e474](https://github.com/abausg/home_widget/commit/a121e474a43e19cfa8e896a876449561eb9e6a4c))

#### `home_widget_generator` - `v0.0.2`

 - **FEAT**: Add support for opening Widgets on Click from Generated Widgets ([#442](https://github.com/abausg/home_widget/issues/442)). ([7e9e2102](https://github.com/abausg/home_widget/commit/7e9e21026b4b7c49b7eda617ee871f8faeb681ff))
 - **FEAT**: Support Images in generated widgets ([#441](https://github.com/abausg/home_widget/issues/441)). ([8932b7c1](https://github.com/abausg/home_widget/commit/8932b7c1ed459a41d46e7dbcb034481f3d0a1ee1))
 - **FEAT**: Add Time-Based Widget Content ([#440](https://github.com/abausg/home_widget/issues/440)). ([70b27061](https://github.com/abausg/home_widget/commit/70b2706118cf8667c772ee1fcb04af51951721ae))
 - **FEAT**: Add support for Localized Text ([#439](https://github.com/abausg/home_widget/issues/439)). ([a121e474](https://github.com/abausg/home_widget/commit/a121e474a43e19cfa8e896a876449561eb9e6a4c))


## 2026-06-07

### Changes

---

Packages with breaking changes:

 - There are no breaking changes in this release.

Packages with other changes:

 - [`home_widget` - `v0.9.3`](#home_widget---v093)

---

#### `home_widget` - `v0.9.3`

 - **FEAT**: Support UIScene Lifecycle ([#423](https://github.com/abausg/home_widget/issues/423)). ([bd899596](https://github.com/abausg/home_widget/commit/bd8995964680fb5507414f54beea4f2e6514b456))


## 2026-06-07

### Changes

---

Packages with breaking changes:

 - There are no breaking changes in this release.

Packages with other changes:

 - [`home_widget` - `v0.9.2+1`](#home_widget---v0921)

---

#### `home_widget` - `v0.9.2+1`

 - **FIX**: Apply kotlin plugin when not built in ([#425](https://github.com/abausg/home_widget/issues/425)). ([fc7e800c](https://github.com/abausg/home_widget/commit/fc7e800c661e2fd6ad951a8df16a04d14e8eacc0))


## 2026-05-25

### Changes

---

Packages with breaking changes:

 - There are no breaking changes in this release.

Packages with other changes:

 - [`home_widget` - `v0.9.2`](#home_widget---v092)

---

#### `home_widget` - `v0.9.2`

 - **FIX**: Add FlutterFramework to iOS SPM package ([#419](https://github.com/abausg/home_widget/issues/419)). ([85aa4bf2](https://github.com/abausg/home_widget/commit/85aa4bf2f56feddf1b8d4c6f6a3954363308317d))
 - **FIX**: Support Android Gradle Plugin 9.x ([#420](https://github.com/abausg/home_widget/issues/420)). ([cb2b4ad5](https://github.com/abausg/home_widget/commit/cb2b4ad530da0a599b283cd109fa01d928dae662))
 - **FIX**: Pin android dependency versions to prevent pre-release pickup ([#418](https://github.com/abausg/home_widget/issues/418)). ([e42f1f7c](https://github.com/abausg/home_widget/commit/e42f1f7cf53f23b0e2e2092463a2ef22f67b6d57))
 - **FEAT**: Support passing appGroupId directly with functions ([#416](https://github.com/abausg/home_widget/issues/416)). ([55e6f435](https://github.com/abausg/home_widget/commit/55e6f435cb573a570a524d662d2f2d0bd2c50f43))


## 2026-04-12

### Changes

---

Packages with breaking changes:

 - There are no breaking changes in this release.

Packages with other changes:

 - [`home_widget` - `v0.9.1`](#home_widget---v091)

---

#### `home_widget` - `v0.9.1`

 - **FEAT**: Configurable widgets for Android ([#396](https://github.com/abausg/home_widget/issues/396)). ([faf16897](https://github.com/abausg/home_widget/commit/faf16897d6667b54799c61fa714eec9247dda1c9))
 - **FEAT**: Add support for `HomeWidget.saveFile` and `HomeWidget.saveImage` ([#409](https://github.com/abausg/home_widget/issues/409)). ([bf965fbf](https://github.com/abausg/home_widget/commit/bf965fbf37e3d14aeb32077184897025014d994f))


## 2026-01-04

### Changes

---

Packages with breaking changes:

 - [`home_widget` - `v0.9.0`](#home_widget---v090)

Packages with other changes:

 - There are no other changes in this release.

---

#### `home_widget` - `v0.9.0`

 - **FIX**: Fix Xcode 26 support for interactive Widgets ([#391](https://github.com/abausg/home_widget/issues/391)). ([35047c6a](https://github.com/abausg/home_widget/commit/35047c6af5f2847652a51eb760c0d2ff70953259))
 - **FIX**: Fix iOS Widget Updating using only `name` parameter ([#381](https://github.com/abausg/home_widget/issues/381)). ([77919dbb](https://github.com/abausg/home_widget/commit/77919dbb464c238149cb7662c9c8bfd47b7f11f9))
 - **BREAKING** **FIX**: Add missing package name to HomeWidget Glance files ([#365](https://github.com/abausg/home_widget/issues/365)). ([caf6a1fe](https://github.com/abausg/home_widget/commit/caf6a1fe4d120b3b26b2b6d7aa1b008420790365))
 - **BREAKING** **FEAT**: Add support for Swift Package Manager ([#393](https://github.com/abausg/home_widget/issues/393)). ([8d3c1ddf](https://github.com/abausg/home_widget/commit/8d3c1ddf4c7b383d4b2028160771828eb9a0033e))
 - **BREAKING** **CHORE**: Upgrade to melos 7.0.0 ([#382](https://github.com/abausg/home_widget/issues/382)). ([66bffb17](https://github.com/abausg/home_widget/commit/66bffb17909890c3a70050488725d75c8aee46db))


## 2025-10-14

### Changes

---

Packages with breaking changes:

 - There are no breaking changes in this release.

Packages with other changes:

 - [`home_widget` - `v0.8.1`](#home_widget---v081)

---

#### `home_widget` - `v0.8.1`

 - **FIX**: Use WorkManager for Interactivity on Android. Improves reliability of clicks ([#361](https://github.com/abausg/home_widget/issues/361)). ([b25f8733](https://github.com/abausg/home_widget/commit/b25f87336913844d92ba6484c3516680beb6a3a2))


## 2025-05-25

### Changes

---

Packages with breaking changes:

 - [`home_widget` - `v0.8.0`](#home_widget---v080)

Packages with other changes:

 - There are no other changes in this release.

---

#### `home_widget` - `v0.8.0`

 - **FEAT**: Configurable Widgets support for iOS ([#348](https://github.com/abausg/home_widget/issues/348)). ([e8809d89](https://github.com/abausg/home_widget/commit/e8809d89c15348cb3ded7769278add51ce4b2379))
 - **FEAT**: Add triggeredFromHomeWidget flag to updateWidget on Android ([#315](https://github.com/abausg/home_widget/issues/315)). ([dc2b9302](https://github.com/abausg/home_widget/commit/dc2b9302c30e6690f1f084e4fad2b1041a1d8c88))
 - **BREAKING** **FEAT**: Default to the device pixel ratio ([#304](https://github.com/abausg/home_widget/issues/304)). ([90522de3](https://github.com/abausg/home_widget/commit/90522de374d5411842e84031453756eeec25ac9e))
 - **BREAKING** **CHORE**: Enable strong language analyzer ([#305](https://github.com/abausg/home_widget/issues/305)). ([1b5df0b3](https://github.com/abausg/home_widget/commit/1b5df0b36e0ccf0c0ffef234faf0ed8731f9ade4))


## 2025-02-06

### Changes

---

Packages with breaking changes:

 - There are no breaking changes in this release.

Packages with other changes:

 - [`home_widget` - `v0.7.0+1`](#home_widget---v0701)

---

#### `home_widget` - `v0.7.0+1`

 - **FIX**: Runtime error when starting App from Widget on Android 15 ([#330](https://github.com/abausg/home_widget/issues/330)). ([64a38eb3](https://github.com/abausg/home_widget/commit/64a38eb39fb6ef20342ac2a5eaf5c9bedf2e6c75))
 - **DOCS**: Move Documentation to docs.page ([#287](https://github.com/abausg/home_widget/issues/287)). ([52ee746a](https://github.com/abausg/home_widget/commit/52ee746ad1d1dd9ef2aa9f1c61e482825f73d9d9))
 - **DOCS**: Improve pubspec metadata ([#283](https://github.com/abausg/home_widget/issues/283)). ([f23c63e8](https://github.com/abausg/home_widget/commit/f23c63e8d393708aaf197ccb54b391d81a765a19))


## 2024-08-28

### Changes

---

Packages with breaking changes:

 - There are no breaking changes in this release.

Packages with other changes:

 - [`home_widget` - `v0.7.0`](#home_widget---v070)

---

#### `home_widget` - `v0.7.0`

 - **DOCS**: Move Documentation to docs.page ([#287](https://github.com/abausg/home_widget/issues/287)). ([52ee746a](https://github.com/abausg/home_widget/commit/52ee746ad1d1dd9ef2aa9f1c61e482825f73d9d9))
 - **DOCS**: Improve pubspec metadata ([#283](https://github.com/abausg/home_widget/issues/283)). ([f23c63e8](https://github.com/abausg/home_widget/commit/f23c63e8d393708aaf197ccb54b391d81a765a19))

