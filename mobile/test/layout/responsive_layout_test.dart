import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saferoute/core/theme/app_tokens.dart';
import 'package:saferoute/core/widgets/design_frame.dart';
import 'package:saferoute/core/widgets/design_layout.dart';

/// The mockups are a fixed 390 × 844 canvas, so "responsive" here means: the canvas must fit
/// every phone without clipping, stay phone-shaped on tablets, and still clear the notch and
/// the gesture bar. These tests pin that contract against the devices that actually break a
/// fixed-frame layout.
///
/// Real sizes (logical px unless noted), from the device list the project targets:
///   320 × 480   small/old Android, 4" — the tightest phone still in use
///   360 × 640   budget Android (Galaxy J/A series)
///   360 × 800   most common Android today (Pixel 4a, Galaxy A5x)
///   390 × 844   the mockup's own reference frame (iPhone 14)
///   412 × 915   large Android (Pixel 7/8)
///   430 × 932   iPhone Pro Max
///   800 × 1280  tablet
///   844 × 390   landscape phone
class DeviceSize {
  const DeviceSize(this.name, this.width, this.height,
      {this.topInset = 0, this.bottomInset = 0});
  final String name;
  final double width;
  final double height;
  final double topInset;
  final double bottomInset;
}

const devices = <DeviceSize>[
  DeviceSize('small 320x480', 320, 480, topInset: 20),
  DeviceSize('budget 360x640', 360, 640, topInset: 24),
  DeviceSize('common 360x800', 360, 800, topInset: 32, bottomInset: 16),
  DeviceSize('mockup 390x844', 390, 844, topInset: 24, bottomInset: 34),
  DeviceSize('large 412x915', 412, 915, topInset: 28, bottomInset: 24),
  DeviceSize('pro max 430x932', 430, 932, topInset: 47, bottomInset: 34),
  DeviceSize('tablet 800x1280', 800, 1280, topInset: 24),
  DeviceSize('landscape 844x390', 844, 390, topInset: 0, bottomInset: 0),
];

/// A stand-in for a real page: the mockup's own measurements, so a scale or clip error shows
/// up as an overflow instead of being absorbed by a flexible child.
Widget probe() {
  return Builder(
    builder: (context) {
      return Padding(
        padding: DesignLayout.pagePadding(context),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(height: 56, color: const Color(0xFF2B59D9)),
            const SizedBox(height: 12),
            Container(
                key: const Key('mid'),
                height: 300,
                color: const Color(0xFF30A46C)),
            const Spacer(),
            Container(
                key: const Key('last'),
                height: 58,
                color: const Color(0xFFE5484D)),
          ],
        ),
      );
    },
  );
}

Future<void> pumpOn(
  WidgetTester tester,
  DeviceSize device, {
  Widget? child,
  double textScale = 1.0,
}) async {
  tester.view.physicalSize = ui.Size(device.width * 2, device.height * 2);
  tester.view.devicePixelRatio = 2;
  tester.view.padding = FakeViewPadding(
    top: device.topInset * 2,
    bottom: device.bottomInset * 2,
  );
  tester.view.viewPadding = FakeViewPadding(
    top: device.topInset * 2,
    bottom: device.bottomInset * 2,
  );
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    MediaQuery(
      data: MediaQueryData(
        size: Size(device.width, device.height),
        padding:
            EdgeInsets.only(top: device.topInset, bottom: device.bottomInset),
        viewPadding:
            EdgeInsets.only(top: device.topInset, bottom: device.bottomInset),
        textScaler: TextScaler.linear(textScale),
      ),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: MaterialApp(
          home: Scaffold(
            body: DesignFrame(child: child ?? probe()),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  group('DesignFrame fits every device', () {
    for (final device in devices) {
      testWidgets('${device.name} renders without overflow', (tester) async {
        await pumpOn(tester, device);
        expect(tester.takeException(), isNull,
            reason: 'a RenderFlex overflow means the frame did not fit '
                '${device.width}x${device.height}');

        // The last block must be on screen and inside the viewport.
        final last = tester.getRect(find.byKey(const Key('last')));
        expect(last.bottom, lessThanOrEqualTo(device.height + 0.5),
            reason: 'the bottom of the page is clipped on ${device.name}');
        expect(last.top, greaterThanOrEqualTo(0));
      });
    }
  });

  group('DesignFrame keeps the design proportions', () {
    testWidgets('scale never distorts: width and height share one factor',
        (tester) async {
      await pumpOn(tester, const DeviceSize('mockup 390x844', 390, 844));
      final rendered = tester.getRect(find.byKey(const Key('mid')));
      // 300 design px tall at scale 1.0 on a 390-wide device.
      expect(rendered.height, closeTo(300, 1));
    });

    testWidgets('a narrow device shrinks instead of clipping', (tester) async {
      await pumpOn(tester, const DeviceSize('small 320x480', 320, 480));
      final rendered = tester.getRect(find.byKey(const Key('mid')));
      final scale =
          DesignScale.scaleOf(tester.element(find.byKey(const Key('mid'))));
      expect(scale, lessThan(1.0));
      // The probe's 300 design px must be 300 * scale on screen, whether width- or
      // height-limited - never clipped to less.
      expect(rendered.height, closeTo(300 * scale, 1));
    });

    testWidgets('a tablet does not stretch the canvas to its full width',
        (tester) async {
      await pumpOn(tester, const DeviceSize('tablet 800x1280', 800, 1280));
      final scale =
          DesignScale.scaleOf(tester.element(find.byKey(const Key('mid'))));
      // Capped at kDesignMaxFrameWidth, so the canvas is at most 480 px wide.
      expect(
          kDesignWidth * scale, lessThanOrEqualTo(kDesignMaxFrameWidth + 0.5));
    });
  });

  group('DesignLayout clears the system insets', () {
    testWidgets('top gap grows with the notch, in design units',
        (tester) async {
      await pumpOn(
          tester, const DeviceSize('mockup 390x844', 390, 844, topInset: 24));
      final shallow =
          DesignLayout.topGap(tester.element(find.byKey(const Key('mid'))));
      expect(shallow, closeTo(DesignLayout.topInset, 0.6),
          reason: 'a 24 px inset is what the mockup 54 already assumes');

      await pumpOn(
          tester, const DeviceSize('pro max 430x932', 430, 932, topInset: 47));
      final deep =
          DesignLayout.topGap(tester.element(find.byKey(const Key('mid'))));
      expect(deep, greaterThan(DesignLayout.topInset),
          reason: 'a 47 px notch must push content further down');
    });

    testWidgets('bottom gap clears the gesture bar', (tester) async {
      await pumpOn(tester,
          const DeviceSize('mockup 390x844', 390, 844, bottomInset: 34));
      final gap =
          DesignLayout.bottomGap(tester.element(find.byKey(const Key('mid'))));
      expect(gap, greaterThan(28));
    });

    testWidgets('no inset on a device without one', (tester) async {
      await pumpOn(tester, const DeviceSize('tablet 800x1280', 800, 1280));
      expect(DesignLayout.topGap(tester.element(find.byKey(const Key('mid')))),
          closeTo(DesignLayout.topInset, 0.6));
    });
  });

  group('text scaling cannot break the fixed measurements', () {
    for (final scale in [1.0, 1.3, 2.0]) {
      testWidgets('OS text scale $scale stays inside the frame',
          (tester) async {
        await pumpOn(tester, const DeviceSize('common 360x800', 360, 800),
            textScale: scale);
        expect(tester.takeException(), isNull);
        final context = tester.element(find.byKey(const Key('mid')));
        final effective = MediaQuery.textScalerOf(context).scale(14) / 14;
        expect(effective, lessThanOrEqualTo(kDesignMaxTextScale + 0.001),
            reason: 'the canvas is already scaled by the device; type must not '
                'be scaled twice');
      });
    }
  });

  testWidgets('renders in Arabic (RTL) too', (tester) async {
    tester.view.physicalSize = const ui.Size(360 * 2, 800 * 2);
    tester.view.devicePixelRatio = 2;
    tester.view.padding = const FakeViewPadding(top: 32 * 2, bottom: 16 * 2);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: DesignFrame(
              child: Builder(
                builder: (context) => Padding(
                  padding: DesignLayout.pagePaddingDirectional(context),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(height: 56, color: const Color(0xFF2B59D9)),
                      const Spacer(),
                      Container(
                          key: const Key('last'),
                          height: 58,
                          color: const Color(0xFFE5484D)),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(tester.getRect(find.byKey(const Key('last'))).bottom,
        lessThanOrEqualTo(800 + 0.5));
  });
}
