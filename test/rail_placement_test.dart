import 'package:duo_rail_kit/duo_rail_kit.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/duo_windows.dart';

/// Example application rule: show a rail at a window width of 720 or more.
bool _wideWindowShowsRail(double windowWidth) => windowWidth >= 720;

void main() {
  group('RailPlacement.of', () {
    /// [hasScope] optionally supplies native values; false tests a missing ancestor.
    Future<RailPlacement?> placementOf(
      WidgetTester tester, {
      required bool hasScope,
      HorizontalEdge? osEdge,
      Size window = const Size(800, 600),
      bool Function(double windowWidth) showsRailByWidth = _wideWindowShowsRail,
    }) async {
      RailPlacement? placement;
      Widget probe = Builder(
        builder: (context) {
          placement = RailPlacement.of(context, showsRailByWidth: showsRailByWidth);
          return const SizedBox.shrink();
        },
      );
      if (hasScope) {
        probe = VerticalBarEdgeScope(edge: osEdge, child: probe);
      }
      await tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData(size: window),
          child: probe,
        ),
      );
      return placement;
    }

    testWidgets('native right edge places the rail on the right and follows the system bar', (tester) async {
      expect(
        await placementOf(tester, hasScope: true, osEdge: HorizontalEdge.right),
        const RailPlacement(edge: HorizontalEdge.right, followsSystemBar: true),
      );
    });

    testWidgets('hidden native status bar in outer landscape propagates statusBarHidden', (tester) async {
      RailPlacement? placement;
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(size: Size(678, 466)),
          child: VerticalBarEdgeScope(
            edge: HorizontalEdge.left,
            statusBarHidden: true,
            child: Builder(
              builder: (context) {
                placement = RailPlacement.of(context, showsRailByWidth: _wideWindowShowsRail);
                return const SizedBox.shrink();
              },
            ),
          ),
        ),
      );
      expect(placement, const RailPlacement(edge: HorizontalEdge.left, followsSystemBar: true, statusBarHidden: true));
    });

    testWidgets('width-based rails reset statusBarHidden to false', (tester) async {
      RailPlacement? placement;
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(size: Size(951, 669)),
          child: VerticalBarEdgeScope(
            edge: null,
            statusBarHidden: true,
            child: Builder(
              builder: (context) {
                placement = RailPlacement.of(context, showsRailByWidth: _wideWindowShowsRail);
                return const SizedBox.shrink();
              },
            ),
          ),
        ),
      );
      expect(placement, const RailPlacement(edge: HorizontalEdge.left, followsSystemBar: false));
    });

    testWidgets('native left edge in Split View also follows the system bar', (tester) async {
      expect(
        await placementOf(tester, hasScope: true, osEdge: HorizontalEdge.left),
        const RailPlacement(edge: HorizontalEdge.left, followsSystemBar: true),
      );
    });

    testWidgets('native edge takes precedence without calling the width rule, even in narrow windows', (tester) async {
      var asked = 0;
      final placement = await placementOf(
        tester,
        hasScope: true,
        osEdge: HorizontalEdge.right,
        window: const Size(466, 678),
        showsRailByWidth: (width) {
          asked++;
          return false;
        },
      );
      expect(placement, const RailPlacement(edge: HorizontalEdge.right, followsSystemBar: true));
      expect(asked, 0);
    });

    testWidgets('null native edge and a true width rule select a left rail without system alignment', (tester) async {
      expect(
        await placementOf(tester, hasScope: true),
        const RailPlacement(edge: HorizontalEdge.left, followsSystemBar: false),
      );
    });

    testWidgets('missing VerticalBarEdge ancestor uses only the width rule', (tester) async {
      expect(
        await placementOf(tester, hasScope: false),
        const RailPlacement(edge: HorizontalEdge.left, followsSystemBar: false),
      );
    });

    testWidgets('width rule receives the window width from MediaQuery.sizeOf', (tester) async {
      double? received;
      await placementOf(
        tester,
        hasScope: false,
        window: const Size(951, 669),
        showsRailByWidth: (width) {
          received = width;
          return true;
        },
      );
      expect(received, 951);
    });

    testWidgets('no native edge and a false width rule return null for bottom navigation', (tester) async {
      expect(await placementOf(tester, hasScope: true, window: const Size(466, 678)), isNull);
      expect(await placementOf(tester, hasScope: false, window: const Size(466, 678)), isNull);
    });
  });

  group('RailPlacement.itemsTopInset and itemsBottomInset', () {
    late RailPlacement placement;

    Widget app(DuoWindow window, {TransitionBuilder? around}) => duoApp(
      window,
      home: Builder(
        builder: (context) {
          final probe = Builder(
            builder: (context) {
              placement = RailPlacement.of(context, showsRailByWidth: (_) => true)!;
              return const SizedBox.shrink();
            },
          );
          return around == null ? probe : around(context, probe);
        },
      ),
    );

    for (final (window, top, bottom) in [
      (outerLandscapeRight, 2.3, 82.0),
      (outerLandscapeRight273, 2.3, 82.0),
      (outerLandscapeLeft, 82.0, 34.0),
      (outerLandscapeLeft273, 82.0, 34.0),
      (outerPortrait, 174.0, 34.0),
      (innerLandscape, 124.0, 34.0),
      (rightWindow, 124.0, 34.0),
      (leftWindow, 16.0, 34.0),
      (firstFrame, 0.0, 0.0),
      (innerPortrait, 0.0, 0.0),
      (iPad, 0.0, 0.0),
    ]) {
      testWidgets('are the distances from the window to the item region: ${window.name}', (tester) async {
        useWindow(tester, window);
        await tester.pumpWidget(app(window));
        expect((placement.itemsTopInset, placement.itemsBottomInset), (top, bottom));
      });
    }

    for (final (name, window) in [
      ('of the other edge', outerLandscapeRight.copyWith(edge: HorizontalEdge.left)),
      ('sampled at another window size', outerLandscapeRight.copyWith(region: outerPortrait.region)),
    ]) {
      testWidgets('are 0 for a region $name', (tester) async {
        useWindow(tester, window);
        await tester.pumpWidget(app(window));
        expect((placement.itemsTopInset, placement.itemsBottomInset), (0, 0));
      });
    }

    testWidgets('follow a region that arrives after the edge', (tester) async {
      useWindow(tester, outerLandscapeRight);
      await tester.pumpWidget(
        app((
          name: outerLandscapeRight.name,
          size: outerLandscapeRight.size,
          padding: outerLandscapeRight.padding,
          edge: outerLandscapeRight.edge,
          region: null,
          platform: outerLandscapeRight.platform,
          statusBarHidden: outerLandscapeRight.statusBarHidden,
        )),
      );
      expect((placement.itemsTopInset, placement.itemsBottomInset), (0, 0));
      await tester.pumpWidget(app(outerLandscapeRight));
      expect((placement.itemsTopInset, placement.itemsBottomInset), (2.3, 82));
    });

    for (final (keyboard, bottom) in [(20.0, 62.0), (34.0, 48.0), (60.0, 22.0), (82.0, 0.0), (300.0, 0.0)]) {
      testWidgets('the bottom leaves out a keyboard of $keyboard', (tester) async {
        useWindow(tester, outerLandscapeRight, keyboard: keyboard);
        await tester.pumpWidget(app(outerLandscapeRight));
        expect(placement.itemsBottomInset, bottom);
      });
    }

    testWidgets('the bottom is 0 above a bar that covers the bottom inset', (tester) async {
      useWindow(tester, outerLandscapeRight);
      await tester.pumpWidget(
        app(
          outerLandscapeRight,
          around: (context, child) => MediaQuery.removePadding(context: context, removeBottom: true, child: child!),
        ),
      );
      expect(placement.itemsBottomInset, 0);
    });
  });

  group('RailPlacement value semantics', () {
    test('equality and hashCode use every field', () {
      const a = RailPlacement(edge: HorizontalEdge.right, followsSystemBar: true);
      const same = RailPlacement(edge: HorizontalEdge.right, followsSystemBar: true);
      const otherEdge = RailPlacement(edge: HorizontalEdge.left, followsSystemBar: true);
      const otherFollows = RailPlacement(edge: HorizontalEdge.right, followsSystemBar: false);
      const otherHidden = RailPlacement(edge: HorizontalEdge.right, followsSystemBar: true, statusBarHidden: true);
      expect(a, same);
      expect(a.hashCode, same.hashCode);
      expect(a, isNot(otherEdge));
      expect(a, isNot(otherFollows));
      expect(a, isNot(otherHidden));
      expect(a.statusBarHidden, isFalse, reason: 'defaults to false');
      expect(otherHidden.toString(), contains('statusBarHidden: true'));
      const otherBottom = RailPlacement(edge: HorizontalEdge.right, followsSystemBar: true, itemsBottomInset: 82);
      expect(a, isNot(otherBottom));
      expect(a.itemsBottomInset, 0, reason: 'defaults to 0');
      expect(otherBottom.toString(), contains('itemsBottomInset: 82'));
      const otherTop = RailPlacement(edge: HorizontalEdge.right, followsSystemBar: true, itemsTopInset: 82);
      expect(a, isNot(otherTop));
      expect(a.itemsTopInset, 0, reason: 'defaults to 0');
      expect(otherTop.toString(), contains('itemsTopInset: 82'));
    });
  });

  group('RailPlacement.railSafeAreaOf', () {
    /// Wraps [device] in native edge then inset scopes, matching production order.
    /// Reads both top-inset policies from one context/build to avoid stale values.
    Future<({EdgeInsets withTop, EdgeInsets withoutTop})> railSafeArea(
      WidgetTester tester,
      DuoWindow device, {
      HorizontalEdge? edge,
    }) async {
      useWindow(tester, device);
      EdgeInsets? withTop;
      EdgeInsets? withoutTop;
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => VerticalBarEdgeScope(
            edge: edge,
            child: SideStatusBarInsets(child: child ?? const SizedBox.shrink()),
          ),
          home: Builder(
            builder: (context) {
              withTop = RailPlacement.railSafeAreaOf(context, receivesAddedTop: true);
              withoutTop = RailPlacement.railSafeAreaOf(context, receivesAddedTop: false);
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      return (withTop: withTop!, withoutTop: withoutTop!);
    }

    testWidgets('Duo columns can keep the added 16-point top while preserving other OS insets', (tester) async {
      expect(
        (await railSafeArea(tester, innerLandscape, edge: HorizontalEdge.right)).withTop,
        const EdgeInsets.fromLTRB(0, 16, 84, 34),
      );
      expect(
        (await railSafeArea(tester, outerLandscapeLeft, edge: HorizontalEdge.left)).withTop,
        const EdgeInsets.fromLTRB(84, 16, 0, 34),
        reason: 'a left column does not add padding on the column-free right edge',
      );
    });

    testWidgets('opting out of the added top restores all four OS insets for Duo columns', (tester) async {
      expect(
        (await railSafeArea(tester, innerLandscape, edge: HorizontalEdge.right)).withoutTop,
        const EdgeInsets.only(right: 84, bottom: 34),
      );
      expect(
        (await railSafeArea(tester, outerLandscapeLeft, edge: HorizontalEdge.left)).withoutTop,
        const EdgeInsets.only(left: 84, bottom: 34),
      );
    });

    // The column-free left window gains top spacing for content, but the rail must not move.
    testWidgets('left Split View uses all four OS insets regardless of the added-top policy', (tester) async {
      final result = await railSafeArea(tester, leftWindow, edge: HorizontalEdge.left);
      expect(
        result.withTop,
        leftWindow.padding,
        reason: 'the added top is excluded for a column-free window even when requested',
      );
      expect(result.withoutTop, leftWindow.padding);
    });

    testWidgets('both policies preserve all insets when SideStatusBarInsets adds nothing', (tester) async {
      // Unadjusted iPad and landscape iPhone safe areas must survive either policy.
      for (final device in [iPadPortrait, iPhone17Landscape]) {
        final result = await railSafeArea(tester, device);
        expect(result.withTop, device.padding, reason: '${device.padding}: receivesAddedTop is true');
        expect(result.withoutTop, device.padding, reason: '${device.padding}: receivesAddedTop is false');
      }
    });

    testWidgets('missing SideStatusBarInsets ancestor leaves application insets unchanged', (tester) async {
      useWindow(tester, innerLandscape);
      late EdgeInsets result;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) {
              result = RailPlacement.railSafeAreaOf(context, receivesAddedTop: true);
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      expect(result, innerLandscape.padding);
    });
  });

  group('RailPlacement.occupiedWidth', () {
    const rightFollowing = RailPlacement(edge: HorizontalEdge.right, followsSystemBar: true);
    const leftByWidth = RailPlacement(edge: HorizontalEdge.left, followsSystemBar: false);

    test('system rail occupies the larger of column width and rail width', () {
      const column = EdgeInsets.only(right: 84, bottom: 34);
      expect(rightFollowing.occupiedWidth(column, 64), 84);
      expect(rightFollowing.occupiedWidth(column, 104), 104);
    });

    test('system rail uses its own width when its edge has no column', () {
      const placement = RailPlacement(edge: HorizontalEdge.left, followsSystemBar: true);
      expect(placement.occupiedWidth(const EdgeInsets.only(right: 84), 64), 64);
      expect(placement.occupiedWidth(const EdgeInsets.only(left: 84), 64), 84);
    });

    test('width-based left rail adds its width after the safe-area inset', () {
      expect(leftByWidth.occupiedWidth(const EdgeInsets.only(left: 62, bottom: 20), 64), 126);
      expect(leftByWidth.occupiedWidth(EdgeInsets.zero, 64), 64);
      expect(leftByWidth.occupiedWidth(const EdgeInsets.only(left: 62), 104), 166);
    });

    test('occupied width ignores the opposite safe-area inset', () {
      expect(leftByWidth.occupiedWidth(const EdgeInsets.only(right: 84), 64), 64);
    });

    // Measured Duo status columns are 84 points across orientations and Split View.
    test('statusColumnWidth matches the measured 84-point Duo column', () {
      expect(RailPlacement.statusColumnWidth, 84);
    });

    test('a statusColumnWidth rail occupies the column once and stays within its width', () {
      const width = RailPlacement.statusColumnWidth;
      expect(rightFollowing.occupiedWidth(const EdgeInsets.only(right: 84, bottom: 34), width), 84);
      expect(rightFollowing.occupiedWidth(const EdgeInsets.only(right: 84, bottom: 20), width), 84);
      const leftColumn = RailPlacement(edge: HorizontalEdge.left, followsSystemBar: true, statusBarHidden: true);
      expect(leftColumn.occupiedWidth(const EdgeInsets.only(left: 84, bottom: 34), width), 84);
      // Without a column, occupied width is just the rail width.
      const splitLeft = RailPlacement(edge: HorizontalEdge.left, followsSystemBar: true);
      expect(splitLeft.occupiedWidth(const EdgeInsets.only(bottom: 34), width), 84);
    });

    test('a systemRailWidth rail occupies 96 over the column and without one', () {
      const width = RailPlacement.systemRailWidth;
      expect(rightFollowing.occupiedWidth(const EdgeInsets.only(right: 84, bottom: 34), width), 96);
      const leftColumn = RailPlacement(edge: HorizontalEdge.left, followsSystemBar: true, statusBarHidden: true);
      expect(leftColumn.occupiedWidth(const EdgeInsets.only(left: 84, bottom: 34), width), 96);
      const splitLeft = RailPlacement(edge: HorizontalEdge.left, followsSystemBar: true);
      expect(splitLeft.occupiedWidth(const EdgeInsets.only(bottom: 34), width), 96);
    });
  });

  group('RailPlacement.systemRailWidth', () {
    test('systemRailWidth is 96', () {
      expect(RailPlacement.systemRailWidth, 96);
    });

    for (final window in [
      innerLandscape,
      rightWindow,
      outerPortrait,
      outerLandscapeRight,
      outerLandscapeLeft,
      leftWindow,
    ]) {
      test('a systemRailWidth rail flush with its edge is centred on the vertical bar: ${window.name}', () {
        final region = window.region!;
        final centre = region.rect.center.dx;
        final fromEdge = region.edge == HorizontalEdge.left ? centre : window.size.width - centre;
        expect(fromEdge, RailPlacement.systemRailWidth / 2);
      });
    }
  });

  group('RailPlacement.centredRailSafeArea', () {
    const top = RailPlacement.statusColumnBottom;

    test('statusColumnBottom is the measured outer-display boundary of approximately 151 plus one', () {
      expect(RailPlacement.statusColumnBottom, 152);
    });

    test('visible right status column clears the right inset and sets top to 152 without changing bottom', () {
      const placement = RailPlacement(edge: HorizontalEdge.right, followsSystemBar: true);
      expect(
        placement.centredRailSafeArea(const EdgeInsets.only(right: 84, bottom: 34)),
        const EdgeInsets.fromLTRB(0, top, 0, 34),
      );
    });

    // The opposite outer-landscape orientation has a right column and hidden status bar.
    test('hidden right status column clears the right inset without adding a top band', () {
      const placement = RailPlacement(edge: HorizontalEdge.right, followsSystemBar: true, statusBarHidden: true);
      expect(
        placement.centredRailSafeArea(const EdgeInsets.only(right: 84, bottom: 34)),
        const EdgeInsets.only(bottom: 34),
      );
    });

    test('hidden left status column clears the left inset without adding a top band', () {
      const placement = RailPlacement(edge: HorizontalEdge.left, followsSystemBar: true, statusBarHidden: true);
      expect(
        placement.centredRailSafeArea(const EdgeInsets.only(left: 84, bottom: 34)),
        const EdgeInsets.only(bottom: 34),
      );
    });

    test('hypothetical visible left status column clears the left inset and sets top to 152', () {
      const placement = RailPlacement(edge: HorizontalEdge.left, followsSystemBar: true);
      expect(
        placement.centredRailSafeArea(const EdgeInsets.only(left: 84, bottom: 34)),
        const EdgeInsets.fromLTRB(0, top, 0, 34),
      );
    });

    test('raises the bottom to the end of the item region, above the camera', () {
      const placement = RailPlacement(
        edge: HorizontalEdge.right,
        followsSystemBar: true,
        statusBarHidden: true,
        itemsBottomInset: 82,
      );
      expect(
        placement.centredRailSafeArea(const EdgeInsets.only(right: 84, bottom: 34)),
        const EdgeInsets.only(bottom: 82),
      );
      expect(
        placement.centredRailSafeArea(const EdgeInsets.only(right: 84, bottom: 100)),
        const EdgeInsets.only(bottom: 100),
        reason: 'a larger bottom inset stays',
      );
    });

    test('raises the top to the start of the item region, below the camera, while the status bar is hidden', () {
      const hidden = RailPlacement(
        edge: HorizontalEdge.left,
        followsSystemBar: true,
        statusBarHidden: true,
        itemsTopInset: 82,
      );
      expect(
        hidden.centredRailSafeArea(const EdgeInsets.only(left: 84, bottom: 34)),
        const EdgeInsets.only(top: 82, bottom: 34),
      );
      expect(
        hidden.centredRailSafeArea(const EdgeInsets.only(left: 84, top: 100, bottom: 34)),
        const EdgeInsets.only(top: 100, bottom: 34),
        reason: 'a larger top inset stays',
      );
      const visible = RailPlacement(edge: HorizontalEdge.right, followsSystemBar: true, itemsTopInset: 174);
      expect(
        visible.centredRailSafeArea(const EdgeInsets.only(right: 84, bottom: 34)),
        const EdgeInsets.fromLTRB(0, RailPlacement.statusColumnBottom, 0, 34),
        reason: 'the status display is the limit while it is visible',
      );
    });

    group('a NavigationRail in outer landscape', () {
      Future<void> pumpRail(WidgetTester tester, DuoWindow window, {required int tabs, required double alignment}) {
        useWindow(tester, window);
        return tester.pumpWidget(
          duoApp(
            window,
            home: Builder(
              builder: (context) {
                final rail = RailLayout.of(context, showsRailByWidth: (_) => false, railWidth: 80);
                return RailSideRow(
                  railEdge: rail.edge,
                  rail: SizedBox(
                    width: rail.occupiedWidth,
                    child: MediaQuery(
                      data: MediaQuery.of(context).copyWith(padding: rail.centredSafeArea),
                      child: NavigationRail(
                        minWidth: rail.width,
                        groupAlignment: alignment,
                        scrollable: true,
                        labelType: NavigationRailLabelType.all,
                        selectedIndex: 0,
                        destinations: [
                          for (var n = 0; n < tabs; n++)
                            NavigationRailDestination(icon: const Icon(Icons.circle), label: Text('Tab $n')),
                        ],
                      ),
                    ),
                  ),
                  content: const SizedBox.expand(),
                );
              },
            ),
          ),
        );
      }

      for (final window in [
        outerLandscapeRight,
        outerLandscapeRight273,
        outerLandscapeLeft,
        outerLandscapeLeft273,
      ]) {
        for (final alignment in [0.0, 1.0]) {
          testWidgets('keeps every tab off the camera, alignment $alignment: ${window.name}', (tester) async {
            final region = window.region!.rect;
            await pumpRail(tester, window, tabs: 5, alignment: alignment);
            expect(tester.getRect(find.byType(Icon).first).top, greaterThanOrEqualTo(region.top));
            expect(tester.getRect(find.text('Tab 4')).bottom, lessThanOrEqualTo(region.bottom));
            final ground = tester.getRect(find.byType(NavigationRail));
            expect((ground.top, ground.bottom), (0, window.size.height), reason: 'the ground stays');

            // Too many to fit: they scroll within the item region.
            await pumpRail(tester, window, tabs: 8, alignment: alignment);
            final viewport = tester.getRect(find.byType(SingleChildScrollView));
            expect(viewport.top, greaterThanOrEqualTo(region.top));
            expect(viewport.bottom, moreOrLessEquals(region.bottom));
          });
        }
      }
    });

    test('column-free left Split View retains its safe area', () {
      const placement = RailPlacement(edge: HorizontalEdge.left, followsSystemBar: true);
      const safeArea = EdgeInsets.only(bottom: 34);
      expect(placement.centredRailSafeArea(safeArea), safeArea);
    });

    test('opposite-edge inset remains unchanged', () {
      const placement = RailPlacement(edge: HorizontalEdge.left, followsSystemBar: true);
      expect(
        placement.centredRailSafeArea(const EdgeInsets.only(right: 84, bottom: 34)),
        const EdgeInsets.only(right: 84, bottom: 34),
      );
    });

    test('width-based left rail retains both 62-point landscape notch insets', () {
      const placement = RailPlacement(edge: HorizontalEdge.left, followsSystemBar: false);
      const notch = EdgeInsets.only(left: 62, right: 62, bottom: 20);
      expect(placement.centredRailSafeArea(notch), notch);
    });

    test('top inset already above 152 is preserved while the rail-edge inset is cleared', () {
      const placement = RailPlacement(edge: HorizontalEdge.right, followsSystemBar: true);
      expect(
        placement.centredRailSafeArea(const EdgeInsets.fromLTRB(0, 160, 84, 34)),
        const EdgeInsets.fromLTRB(0, 160, 0, 34),
      );
    });
  });
}
