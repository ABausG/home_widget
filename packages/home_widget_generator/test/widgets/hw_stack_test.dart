import 'package:home_widget_generator/home_widget_generator.dart';
import 'package:test/test.dart';

const _a = HWText(HWString.fixed('a'));
const _b = HWText(HWString.fixed('b'));
const _hidden = HWDataOnly([HWString('hidden')]);

String _text(String content) => 'Text(text = "$content", '
    'style = TextStyle(color = GlanceTheme.colors.onSurface))';

void main() {
  group('HWStack', () {
    const inRow = HWEmitContext(enclosingLinearAxis: HWAxis.horizontal);
    const inColumn = HWEmitContext(enclosingLinearAxis: HWAxis.vertical);

    group('model', () {
      test('stacks its children at the top start, loosely, by default', () {
        const stack = HWStack(children: [_a, _b]);
        expect(stack.alignment, HWAlignment.topStart);
        expect(stack.fit, HWStackFit.loose);
      });

      test('lists the children as they were written', () {
        const stack = HWStack(fit: HWStackFit.expand, children: [_a, _b]);
        expect(stack.childWidgets, [_a, _b]);
        expect(stack.descendants, hasLength(3));
      });

      test('collects what the children contribute', () {
        const stack = HWStack(
          children: [
            HWText(HWString('k')),
            HWImage(HWImageData('avatar')),
          ],
        );
        expect(
          stack.dataDependencies,
          containsAll(<HWDataType<dynamic>>[
            const HWString('k'),
            const HWImageData('avatar'),
          ]),
        );
      });

      test('an empty loose stack renders nothing', () {
        const empty = HWStack(children: []);
        expect(empty.swiftRendersNothing, isTrue);
        expect(empty.kotlinRendersNothing, isTrue);
        expect(empty.toSwift(0, dataExpr: 'data'), isEmpty);
        expect(empty.toKotlin(0, dataExpr: 'data'), isEmpty);
        expect(empty.kotlinImports, isEmpty);

        const hidden = HWStack(children: [_hidden]);
        expect(hidden.swiftRendersNothing, isTrue);
        expect(hidden.kotlinRendersNothing, isTrue);
      });

      test('an expanding stack with nothing to show still fills', () {
        const stack = HWStack(fit: HWStackFit.expand, children: [_hidden]);
        expect(stack.swiftRendersNothing, isFalse);
        expect(stack.kotlinRendersNothing, isFalse);
        expect(
          stack.toSwift(0, dataExpr: 'data'),
          'ZStack(alignment: .topLeading) {\n'
          '}\n'
          '.frame(maxWidth: .infinity, maxHeight: .infinity, '
          'alignment: .topLeading)\n'
          '.clipped()',
        );
        expect(
          stack.toKotlin(0, dataExpr: 'data'),
          'Box(modifier = GlanceModifier.fillMaxSize(), '
          'contentAlignment = Alignment.TopStart) {\n'
          '}',
        );
      });

      test('a stack holding something renders', () {
        expect(const HWStack(children: [_a]).swiftRendersNothing, isFalse);
        expect(const HWStack(children: [_a]).kotlinRendersNothing, isFalse);
      });

      test('places a frame larger than itself by its own alignment', () {
        expect(
          const HWStack(alignment: HWAlignment.bottomEnd, children: [_a])
              .swiftFrameAlignment,
          '.bottomTrailing',
        );
        expect(
          const HWSizedBox(
            width: 64,
            height: 64,
            child: HWStack(
              alignment: HWAlignment.bottomEnd,
              children: [_a],
            ),
          ).toSwift(0, dataExpr: 'data'),
          endsWith(
            '.frame(width: 64.0, height: 64.0, alignment: .bottomTrailing)\n'
            '.clipped()',
          ),
        );
      });
    });

    group('iOS (SwiftUI)', () {
      test('a loose stack is a clipped ZStack', () {
        expect(
          const HWStack(alignment: HWAlignment.centerEnd, children: [_a, _b])
              .toSwift(0, dataExpr: 'data'),
          'ZStack(alignment: .trailing) {\n'
          '    Text(verbatim: "a")\n'
          '    Text(verbatim: "b")\n'
          '}\n'
          '.clipped()',
        );
      });

      test('an expanding stack frames itself and every child', () {
        expect(
          const HWStack(
            fit: HWStackFit.expand,
            alignment: HWAlignment.center,
            children: [_a],
          ).toSwift(0, dataExpr: 'data'),
          'ZStack(alignment: .center) {\n'
          '    Text(verbatim: "a")\n'
          '    .frame(maxWidth: .infinity, maxHeight: .infinity, '
          'alignment: .center)\n'
          '}\n'
          '.frame(maxWidth: .infinity, maxHeight: .infinity, '
          'alignment: .center)\n'
          '.clipped()',
        );
      });

      test('a child that places itself is left alone', () {
        expect(
          const HWStack(
            fit: HWStackFit.expand,
            alignment: HWAlignment.center,
            children: [HWAlign(alignment: HWAlignment.topEnd, child: _a)],
          ).toSwift(0, dataExpr: 'data'),
          'ZStack(alignment: .center) {\n'
          '    Text(verbatim: "a")\n'
          '    .frame(maxWidth: .infinity, maxHeight: .infinity, '
          'alignment: .topTrailing)\n'
          '}\n'
          '.frame(maxWidth: .infinity, maxHeight: .infinity, '
          'alignment: .center)\n'
          '.clipped()',
        );
      });

      test('a child filling both axes gets no frame of the stack', () {
        expect(
          const HWStack(
            fit: HWStackFit.expand,
            alignment: HWAlignment.center,
            children: [HWSizedBox.expand(child: _a)],
          ).toSwift(0, dataExpr: 'data'),
          'ZStack(alignment: .center) {\n'
          '    Text(verbatim: "a")\n'
          '    .frame(maxWidth: .infinity, maxHeight: .infinity, '
          'alignment: .topLeading)\n'
          '}\n'
          '.frame(maxWidth: .infinity, maxHeight: .infinity, '
          'alignment: .center)\n'
          '.clipped()',
        );
      });

      test('a child rendering nothing takes no room in the stack', () {
        expect(
          const HWStack(children: [_hidden, _a]).toSwift(0, dataExpr: 'data'),
          'ZStack(alignment: .topLeading) {\n'
          '    Text(verbatim: "a")\n'
          '}\n'
          '.clipped()',
        );
      });

      test('respects the indent it is emitted at', () {
        expect(
          const HWStack(children: [_a]).toSwift(1, dataExpr: 'data'),
          '    ZStack(alignment: .topLeading) {\n'
          '        Text(verbatim: "a")\n'
          '    }\n'
          '    .clipped()',
        );
      });
    });

    group('Android (Glance)', () {
      test('a loose stack is a Box asking for no room', () {
        expect(
          const HWStack(alignment: HWAlignment.bottomCenter, children: [_a, _b])
              .toKotlin(0, dataExpr: 'data'),
          'Box(contentAlignment = Alignment.BottomCenter) {\n'
          '    ${_text('a')}\n'
          '    ${_text('b')}\n'
          '}',
        );
      });

      test('an expanding stack fills, and each child fills it', () {
        expect(
          const HWStack(
            fit: HWStackFit.expand,
            alignment: HWAlignment.center,
            children: [_a],
          ).toKotlin(0, dataExpr: 'data'),
          'Box(modifier = GlanceModifier.fillMaxSize(), '
          'contentAlignment = Alignment.Center) {\n'
          '    Box(modifier = GlanceModifier.fillMaxSize(), '
          'contentAlignment = Alignment.Center) {\n'
          '        ${_text('a')}\n'
          '    }\n'
          '}',
        );
      });

      test('a child that places itself is not nested in a second Box', () {
        expect(
          const HWStack(
            fit: HWStackFit.expand,
            alignment: HWAlignment.center,
            children: [HWAlign(alignment: HWAlignment.topEnd, child: _a)],
          ).toKotlin(0, dataExpr: 'data'),
          'Box(modifier = GlanceModifier.fillMaxSize(), '
          'contentAlignment = Alignment.Center) {\n'
          '    Box(modifier = GlanceModifier.fillMaxSize(), '
          'contentAlignment = Alignment.TopEnd) {\n'
          '        ${_text('a')}\n'
          '    }\n'
          '}',
        );
      });

      test('a child filling both axes is not nested in a Box of the stack', () {
        expect(
          const HWAlign(
            child: HWStack(
              fit: HWStackFit.expand,
              children: [HWSizedBox.expand(child: _a)],
            ),
          ).toKotlin(0, dataExpr: 'data'),
          'Box(modifier = GlanceModifier.fillMaxSize(), '
          'contentAlignment = Alignment.Center) {\n'
          '    Box(modifier = GlanceModifier.fillMaxSize(), '
          'contentAlignment = Alignment.TopStart) {\n'
          '        Text(modifier = GlanceModifier.fillMaxSize(), text = "a", '
          'style = TextStyle(color = GlanceTheme.colors.onSurface))\n'
          '    }\n'
          '}',
        );
        expect(
          const HWStack(
            fit: HWStackFit.expand,
            children: [
              HWStack(fit: HWStackFit.expand, children: [_a]),
              HWSizedBox(
                width: double.infinity,
                height: double.infinity,
                child: _b,
              ),
            ],
          ).toKotlin(0, dataExpr: 'data'),
          'Box(modifier = GlanceModifier.fillMaxSize(), '
          'contentAlignment = Alignment.TopStart) {\n'
          '    Box(modifier = GlanceModifier.fillMaxSize(), '
          'contentAlignment = Alignment.TopStart) {\n'
          '        Box(modifier = GlanceModifier.fillMaxSize(), '
          'contentAlignment = Alignment.TopStart) {\n'
          '            ${_text('a')}\n'
          '        }\n'
          '    }\n'
          '    Text(modifier = GlanceModifier.fillMaxSize(), text = "b", '
          'style = TextStyle(color = GlanceTheme.colors.onSurface))\n'
          '}',
        );
      });

      test('a loose stack asks for the room of every branch a child can pick',
          () {
        const conditional = HWStack(
          children: [
            HWBoolConditional(
              data: HWBool('flag', defaultValue: false),
              whenTrue: HWSizedBox.expand(child: _a),
              whenFalse: _b,
            ),
          ],
        );
        expect(
          conditional.toKotlin(0, dataExpr: 'data'),
          startsWith(
            'Box(modifier = GlanceModifier.fillMaxSize(), '
            'contentAlignment = Alignment.TopStart) {\n'
            '    if (data.flag == true) {\n',
          ),
        );
        expect(
          conditional.kotlinImports,
          contains('import androidx.glance.layout.fillMaxSize'),
        );

        const adaptive = HWStack(
          children: [
            HWSizeAdaptive(
              small: _a,
              large: HWSizedBox(width: double.infinity, child: _b),
            ),
          ],
        );
        expect(
          adaptive.toKotlin(0, dataExpr: 'data'),
          startsWith(
            'Box(modifier = GlanceModifier.fillMaxWidth(), '
            'contentAlignment = Alignment.TopStart) {\n'
            '    when (LocalSize.current) {\n',
          ),
        );

        expect(
          const HWStack(
            children: [
              _a,
              HWDataExists(
                data: HWString('maybe'),
                whenPresent: _hidden,
                whenAbsent: HWSizedBox.expand(child: _hidden),
              ),
            ],
          ).toKotlin(0, dataExpr: 'data'),
          startsWith('Box(contentAlignment = Alignment.TopStart) {'),
        );
      });

      test('shares the main axis of an enclosing stack by weight', () {
        expect(
          const HWStack(fit: HWStackFit.expand, children: [_a])
              .toKotlin(0, dataExpr: 'data', context: inColumn),
          startsWith(
            'Box(modifier = GlanceModifier.defaultWeight().fillMaxWidth(), ',
          ),
        );
        expect(
          const HWStack(fit: HWStackFit.expand, children: [_a])
              .toKotlin(0, dataExpr: 'data', context: inRow),
          startsWith(
            'Box(modifier = GlanceModifier.defaultWeight().fillMaxHeight(), ',
          ),
        );
        expect(
          const HWStack(children: [_a])
              .toKotlin(0, dataExpr: 'data', context: inColumn),
          startsWith('Box(contentAlignment = Alignment.TopStart) {'),
        );
      });

      test('a loose stack asks for the room its children ask for', () {
        const aligned = HWStack(children: [HWAlign(child: _a)]);
        expect(
          aligned.toKotlin(0, dataExpr: 'data'),
          startsWith(
            'Box(modifier = GlanceModifier.fillMaxSize(), '
            'contentAlignment = Alignment.TopStart) {',
          ),
        );
        expect(
          aligned.toKotlin(0, dataExpr: 'data', context: inColumn),
          startsWith(
            'Box(modifier = GlanceModifier.defaultWeight().fillMaxWidth(), ',
          ),
        );
        expect(
          aligned.toKotlin(0, dataExpr: 'data', context: inRow),
          startsWith(
            'Box(modifier = GlanceModifier.defaultWeight().fillMaxHeight(), ',
          ),
        );
        expect(
          aligned.kotlinImports,
          containsAll(<String>[
            'import androidx.glance.GlanceModifier',
            'import androidx.glance.layout.fillMaxSize',
          ]),
        );
      });

      test('a loose stack asks for one axis while only one is asked for', () {
        const bar = HWStack(
          children: [HWSizedBox(width: double.infinity, child: _a)],
        );
        expect(
          bar.toKotlin(0, dataExpr: 'data'),
          startsWith(
            'Box(modifier = GlanceModifier.fillMaxWidth(), '
            'contentAlignment = Alignment.TopStart) {',
          ),
        );
        expect(
          bar.kotlinImports,
          allOf(
            contains('import androidx.glance.layout.fillMaxWidth'),
            isNot(contains('import androidx.glance.layout.fillMaxSize')),
          ),
        );
        expect(
          bar.toKotlin(0, dataExpr: 'data', context: inRow),
          startsWith('Box(modifier = GlanceModifier.defaultWeight(), '),
        );
      });

      test('a child rendering nothing asks for no room either', () {
        expect(
          const HWStack(
            children: [_a, HWSizedBox.expand(child: _hidden)],
          ).toKotlin(0, dataExpr: 'data'),
          startsWith('Box(contentAlignment = Alignment.TopStart) {'),
        );
      });

      test('a Box is no linear layout, so a child fills rather than weighs',
          () {
        expect(
          const HWColumn(
            children: [
              HWStack(children: [HWSizedBox.expand(child: _a)]),
            ],
          ).toKotlin(0, dataExpr: 'data'),
          contains('Text(modifier = GlanceModifier.fillMaxSize(), '
              'text = "a", '),
        );
      });

      test('a conditional child is emitted inside the Box', () {
        expect(
          const HWStack(
            children: [
              HWBoolConditional(
                data: HWBool('flag', defaultValue: false),
                whenTrue: _a,
                whenFalse: _b,
              ),
            ],
          ).toKotlin(0, dataExpr: 'data'),
          'Box(contentAlignment = Alignment.TopStart) {\n'
          '    if (data.flag == true) {\n'
          '        ${_text('a')}\n'
          '    } else {\n'
          '        ${_text('b')}\n'
          '    }\n'
          '}',
        );
      });

      test('a child rendering nothing is no child of the Box', () {
        expect(
          const HWStack(children: [_hidden, _a]).toKotlin(0, dataExpr: 'data'),
          'Box(contentAlignment = Alignment.TopStart) {\n'
          '    ${_text('a')}\n'
          '}',
        );
        expect(
          const HWStack(fit: HWStackFit.expand, children: [_hidden, _a])
              .toKotlin(0, dataExpr: 'data'),
          'Box(modifier = GlanceModifier.fillMaxSize(), '
          'contentAlignment = Alignment.TopStart) {\n'
          '    Box(modifier = GlanceModifier.fillMaxSize(), '
          'contentAlignment = Alignment.TopStart) {\n'
          '        ${_text('a')}\n'
          '    }\n'
          '}',
        );
      });

      test('kotlinImports follow what is emitted', () {
        expect(
          const HWStack(children: [_a]).kotlinImports,
          allOf(
            containsAll(<String>[
              'import androidx.glance.layout.Box',
              'import androidx.glance.layout.Alignment',
              'import androidx.glance.text.Text',
            ]),
            isNot(contains('import androidx.glance.GlanceModifier')),
          ),
        );
        expect(
          const HWStack(fit: HWStackFit.expand, children: [_a]).kotlinImports,
          containsAll(<String>[
            'import androidx.glance.GlanceModifier',
            'import androidx.glance.layout.fillMaxSize',
          ]),
        );
        expect(
          const HWStack(fit: HWStackFit.expand, children: [_a])
              .kotlinImportsIn(HWAxis.vertical),
          containsAll(<String>[
            'import androidx.glance.layout.fillMaxWidth',
            'import androidx.glance.layout.fillMaxSize',
          ]),
        );
        expect(
          const HWStack(children: [_a]).kotlinImportsIn(HWAxis.vertical),
          isNot(contains('import androidx.glance.layout.fillMaxWidth')),
        );
        expect(
          const HWStack(children: [_hidden]).kotlinImports,
          isEmpty,
        );
      });

      test('a stack in a spaced column takes the gap on its own Box', () {
        expect(
          const HWColumn(
            spacing: 8,
            children: [
              _a,
              HWStack(children: [_b]),
            ],
          ).toKotlin(0, dataExpr: 'data'),
          contains(
            'Box(modifier = GlanceModifier.padding(top = 8.0.dp), '
            'contentAlignment = Alignment.TopStart) {',
          ),
        );
      });

      group('a picture under expand', () {
        const cover = HWImage(HWImageData('mascot'), fit: HWImageFit.cover);

        test('fills the stack', () {
          expect(
            const HWStack(fit: HWStackFit.expand, children: [cover])
                .toKotlin(0, dataExpr: 'data'),
            '''
Box(modifier = GlanceModifier.fillMaxSize(), contentAlignment = Alignment.TopStart) {
    Box(modifier = GlanceModifier.fillMaxSize(), contentAlignment = Alignment.TopStart) {
        data.mascot?.let { path -> hwDecodeImage(context, path, null, null) }
            ?.let { bitmap ->
                Image(
                    provider = ImageProvider(bitmap),
                    contentDescription = null,
                    contentScale = ContentScale.Crop,
                    modifier = GlanceModifier.fillMaxSize(),
                )
            }
    }
}''',
          );
        });

        test('fills the stack as the Android side of an HWAdaptive', () {
          const stack = HWStack(
            fit: HWStackFit.expand,
            children: [HWAdaptive(ios: _a, android: cover)],
          );
          expect(
            stack.toKotlin(0, dataExpr: 'data'),
            const HWStack(fit: HWStackFit.expand, children: [cover])
                .toKotlin(0, dataExpr: 'data'),
          );
        });

        test('fills the stack in each slot of an HWAppearanceAdaptive', () {
          final filledImage = RegExp(
            r'contentScale = ContentScale\.\w+,\s+'
            r'modifier = GlanceModifier\.fillMaxSize\(\),',
          );
          for (final slots in const [
            HWAppearanceAdaptive(light: cover, dark: _a),
            HWAppearanceAdaptive(light: _a, dark: cover),
          ]) {
            final code = HWStack(fit: HWStackFit.expand, children: [slots])
                .toKotlin(0, dataExpr: 'data');
            expect(code, contains('hwIsNight(context)'));
            expect(code, contains(filledImage));
          }
        });

        test('keeps the size it sets itself, placed by the alignment', () {
          expect(
            const HWStack(
              fit: HWStackFit.expand,
              alignment: HWAlignment.bottomEnd,
              children: [HWImage(HWImageData('badge'), width: 24, height: 24)],
            ).toKotlin(0, dataExpr: 'data'),
            allOf(
              contains(
                'contentAlignment = Alignment.BottomEnd) {\n        data',
              ),
              contains(
                'modifier = GlanceModifier.width(24.0.dp).height(24.0.dp),',
              ),
            ),
          );
        });

        test('fills in a branch picked at runtime', () {
          expect(
            const HWStack(
              fit: HWStackFit.expand,
              children: [
                HWDataExists(
                  data: HWImageData('mascot'),
                  whenPresent: cover,
                  whenAbsent: _a,
                ),
              ],
            ).toKotlin(0, dataExpr: 'data'),
            allOf(
              contains('modifier = GlanceModifier.fillMaxSize(),\n'),
              contains('            ${_text('a')}'),
            ),
          );
        });

        test('imports the fill', () {
          expect(
            const HWStack(
              fit: HWStackFit.expand,
              children: [HWImage(HWImageData('a'), width: 24)],
            ).kotlinImports,
            contains('import androidx.glance.layout.fillMaxHeight'),
          );
        });

        test('is left as it is in a loose stack', () {
          expect(
            const HWStack(children: [cover]).toKotlin(0, dataExpr: 'data'),
            isNot(contains('modifier = GlanceModifier.fillMaxSize(),\n')),
          );
        });

        test('is resized by the frame SwiftUI aligns it in', () {
          expect(
            const HWStack(fit: HWStackFit.expand, children: [cover])
                .toSwift(0, dataExpr: 'data'),
            '''
ZStack(alignment: .topLeading) {
    Group {
        if let path = data.mascot, let uiImage = hwDecodeImage(path, nil, nil, widgetFamily) {
            Image(uiImage: uiImage)
                .resizable()
                .aspectRatio(contentMode: .fill)
                .clipped()
        }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
}
.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
.clipped()''',
          );
        });
      });

      group('an icon under expand', () {
        const icon = HWIcon.glyph(
          0xE88A,
          font: HWIconFont(family: 'MaterialIcons'),
          size: 32,
        );
        const glyph = 'Image(modifier = GlanceModifier.size(32.dp), '
            'provider = ImageProvider(HomeWidgetFonts.iconBitmap(context, '
            'R.font.hw_font_home_widget__icons_materialicons, 0xE88A, 32f)), '
            'contentDescription = null, '
            'colorFilter = ColorFilter.tint(GlanceTheme.colors.onSurface))';
        const pad = 'padding(start = 8.0.dp, top = 8.0.dp, '
            'end = 8.0.dp, bottom = 8.0.dp)';
        const padded = HWPadding(padding: HWEdgeInsets.all(8), child: icon);
        const flag = HWBool('flag', defaultValue: true);
        const context = HWEmitContext(androidLaunchActivity: 'MainActivity');

        String placed(HWWidget child, {HWStackFit fit = HWStackFit.expand}) =>
            HWStack(
              fit: fit,
              alignment: HWAlignment.bottomEnd,
              children: [child],
            ).toKotlin(0, dataExpr: 'data', context: context);

        HWBoolConditional branch(HWWidget whenTrue) =>
            HWBoolConditional(data: flag, whenTrue: whenTrue, whenFalse: _a);

        test('a padded icon in a branch is placed by the alignment', () {
          expect(
            placed(branch(padded)),
            '''
Box(modifier = GlanceModifier.fillMaxSize(), contentAlignment = Alignment.BottomEnd) {
    Box(modifier = GlanceModifier.fillMaxSize(), contentAlignment = Alignment.BottomEnd) {
        if (data.flag == true) {
            Box(modifier = GlanceModifier.$pad) {
                $glyph
            }
        } else {
            ${_text('a')}
        }
    }
}''',
          );
        });

        test('a padded icon is placed in what every choice picks', () {
          for (final choice in [
            const HWDataExists(
              data: HWString('note'),
              whenPresent: padded,
              whenAbsent: _a,
            ),
            const HWAppearanceAdaptive(light: padded, dark: _a),
            const HWAppearanceAdaptive(light: _a, dark: padded),
            HWAdaptive(ios: padded, android: branch(padded)),
            const HWSizeAdaptive(small: padded, medium: _a),
          ]) {
            expect(
              placed(choice),
              allOf(
                contains('Box(modifier = GlanceModifier.$pad) {\n'),
                isNot(contains('Alignment.Center')),
              ),
              reason: '$choice',
            );
          }
        });

        test('a bare icon in a branch gets no Box of its own', () {
          expect(
            placed(branch(icon)),
            contains('if (data.flag == true) {\n            $glyph\n'),
          );
        });

        test('a padded icon is placed without a choice and in a loose stack',
            () {
          for (final code in [
            placed(padded),
            placed(branch(padded), fit: HWStackFit.loose),
          ]) {
            expect(
              code,
              allOf(
                contains('Box(modifier = GlanceModifier.$pad) {\n'),
                isNot(contains('Alignment.Center')),
              ),
            );
          }
        });

        test('a padded icon is placed behind a choice in a branch', () {
          for (final nested in <HWWidget>[
            branch(padded),
            const HWAppearanceAdaptive(light: padded, dark: _a),
            HWButton('tap', child: branch(padded)),
            HWLink('open', url: 'app://open', child: branch(padded)),
            const HWSizedBox(child: padded),
          ]) {
            for (final choice in <HWWidget>[
              branch(nested),
              HWAppearanceAdaptive(light: nested, dark: _a),
            ]) {
              expect(
                placed(choice),
                allOf(
                  contains('$pad) {\n'),
                  isNot(contains('fillMaxSize().$pad')),
                  isNot(contains('Alignment.Center')),
                ),
                reason: '$choice',
              );
            }
          }
        });

        test('a picture still fills next to a placed icon', () {
          final code = placed(
            const HWBoolConditional(
              data: flag,
              whenTrue: HWImage(HWImageData('mascot'), fit: HWImageFit.cover),
              whenFalse: padded,
            ),
          );
          expect(code, contains('modifier = GlanceModifier.fillMaxSize(),\n'));
          expect(code, contains('Box(modifier = GlanceModifier.$pad) {\n'));
          expect(code, isNot(contains('Alignment.Center')));
        });

        test('a background or a tap area around it keeps to the padded icon',
            () {
          for (final wrapper in const <HWWidget>[
            HWColoredBox(color: HWColor.fixed(0xFFFF0000), child: padded),
            HWDecoratedBox(
              decoration: HWBoxDecoration(color: HWColor.fixed(0xFFFF0000)),
              child: padded,
            ),
            HWLink('open', url: 'app://open', child: padded),
            HWButton('tap', child: padded),
          ]) {
            expect(
              placed(branch(wrapper)),
              allOf(
                contains('.$pad) {\n                $glyph\n'),
                isNot(contains('fillMaxSize().$pad')),
                isNot(contains('Alignment.Center')),
              ),
              reason: '$wrapper',
            );
          }
        });

        test('a sized box in a branch still centers the icon in its size', () {
          expect(
            placed(
              branch(const HWSizedBox(width: 48, height: 48, child: icon)),
            ),
            contains(
              'Box(modifier = GlanceModifier.width(48.0.dp).height(48.0.dp), '
              'contentAlignment = Alignment.Center) {\n'
              '                $glyph\n',
            ),
          );
          expect(
            placed(branch(const HWSizedBox(width: 48, child: icon))),
            contains(
              'Box(modifier = GlanceModifier.width(48.0.dp), '
              'contentAlignment = Alignment.Center) {\n',
            ),
          );
          expect(
            placed(branch(const HWSizedBox.expand(child: padded))),
            contains(
              'Box(modifier = GlanceModifier.fillMaxSize().$pad) {\n'
              '                Box(modifier = GlanceModifier.fillMaxSize(), '
              'contentAlignment = Alignment.Center) {\n'
              '                    $glyph\n',
            ),
          );
          expect(
            placed(const HWSizedBox(width: 48, height: 48, child: icon)),
            contains(
              'Box(modifier = GlanceModifier.width(48.0.dp).height(48.0.dp), '
              'contentAlignment = Alignment.Center) {\n'
              '            $glyph\n',
            ),
          );
        });

        test('a bordered box in a branch still fills, the icon centered in it',
            () {
          expect(
            placed(
              branch(
                const HWDecoratedBox(
                  decoration: HWBoxDecoration(
                    border: HWBoxBorder(
                      thickness: 2,
                      color: HWColor.fixed(0xFF000000),
                    ),
                  ),
                  child: padded,
                ),
              ),
            ),
            allOf(
              contains('modifier = GlanceModifier.fillMaxSize().background('),
              contains(
                'Box(modifier = GlanceModifier.fillMaxSize().$pad) {\n'
                '                        Box(modifier = '
                'GlanceModifier.fillMaxSize(), '
                'contentAlignment = Alignment.Center) {\n',
              ),
            ),
          );
        });
      });
    });

    group('baseline', () {
      test('has no baseline of its own', () {
        expect(const HWStack(children: [_a]).kotlinReportsBaseline, isFalse);
        expect(const HWStack(children: [_a]).kotlinBaselineText(), isNull);
        expect(const HWStack(children: [_a]).kotlinPaddingAddsRoom, isTrue);
      });

      test('a baseline row leaves it at the top', () {
        final node = HWRow(
          children: [
            HWText(
              HWString.fixed('50'),
              style: HWTextStyle(fontFamily: 'Chewy', fontSize: 28),
            ),
            HWText(HWString.fixed('Points'), style: HWTextStyle(fontSize: 14)),
            const HWStack(children: [_a]),
          ],
          crossAxisAlignment: HWCrossAxisAlignment.baseline,
        );
        final result = node.toKotlin(0, dataExpr: 'data');
        expect('HomeWidgetFonts.baselinePadding('.allMatches(result).length, 2);
        expect(
          result,
          contains('Box(contentAlignment = Alignment.TopStart) {'),
        );
      });
    });
  });
}
