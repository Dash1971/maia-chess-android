import 'fixtures/view.dart';

import 'dart:ui' as ui;

import 'package:chessground/chessground.dart' as cg;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maia_chess/main.dart';
import 'package:maia_chess/l10n/app_localizations.dart';

import 'fixtures/widget_actions.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  BoardPreferencesController controller() =>
      BoardPreferencesController(write: (_) async {});
  Widget app(
    BoardPreferencesController preferences,
    Widget home, {
    Locale locale = const Locale('en'),
    double scale = 1,
    Brightness brightness = Brightness.dark,
  }) => BoardPreferencesScope(
    controller: preferences,
    child: MaterialApp(
      locale: locale,
      theme: ThemeData(brightness: brightness),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
      home: home,
    ),
  );

  test(
    'approved catalog is explicit and unknown or restricted IDs fall back',
    () {
      expect(BoardDesign.values.length, 25);
      expect(PieceDesign.values.length, 16);
      final value = BoardPreferences.decode(
        '{"board":"future","pieces":"california","coordinates":false}',
      );
      expect(value.board, BoardDesign.brown);
      expect(value.pieces, PieceDesign.cburnett);
      expect(value.coordinates, isFalse);
      final choice = value.copyWith(
        board: BoardDesign.wood4,
        pieces: PieceDesign.kiwenSuwi,
      );
      expect(BoardPreferences.decode(choice.encode()).board, BoardDesign.wood4);
      expect(
        BoardPreferences.decode(choice.encode()).pieces,
        PieceDesign.kiwenSuwi,
      );
      expect(
        BoardPreferences.decode('{"coordinates":false}').board,
        BoardDesign.brown,
      );
    },
  );

  for (final pieceSets in [false, true]) {
    testWidgets(
      'the ${pieceSets ? 'piece' : 'board'} picker decodes artwork at the size shown',
      (tester) async {
        await tester.pumpWidgetAndSettle(
          app(controller(), BoardStylePicker(pieceSets: pieceSets)),
        );
        final images = tester.widgetList<Image>(find.byType(Image)).toList();
        expect(images, isNotEmpty);
        for (final image in images) {
          expect(image.image, isA<ResizeImage>());
          final resize = image.image as ResizeImage;
          // Every board file is 800 px or larger.
          expect(resize.width ?? resize.height, lessThan(800));
        }
      },
    );
  }

  testWidgets('every approved piece and board asset is available offline', (
    tester,
  ) async {
    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    final paths = manifest
        .listAssets()
        .where((path) => path.startsWith('packages/chessground/assets/'))
        .toSet();
    expect(paths, isNotEmpty);
    for (final path in paths) {
      final bytes = await rootBundle.load(path);
      expect(bytes.lengthInBytes, greaterThan(0));
      for (final variant in manifest.getAssetVariants(path)!) {
        final bytes = await rootBundle.load(variant.key);
        expect(bytes.lengthInBytes, greaterThan(0));
      }
    }
    for (final pieces in PieceDesign.values) {
      expect(pieces.assets.length, 12);
      for (final image in pieces.assets.values) {
        expect(paths, contains(image.keyName));
      }
    }
    for (final board in BoardDesign.values) {
      for (final background in [
        board.scheme.background,
        board.scheme.whiteCoordBackground,
        board.scheme.blackCoordBackground,
      ]) {
        if (background is cg.ImageChessboardBackground) {
          expect(paths, contains(background.image.keyName));
        }
      }
    }
  });

  testWidgets(
    'board and piece selectors preserve each other and expose selected semantics',
    (tester) async {
      setTestView(tester, const Size(390, 1000));
      final prefs = controller();
      addTearDown(prefs.dispose);
      await tester.pumpWidgetAndSettle(
        app(
          prefs,
          const Scaffold(
            body: SingleChildScrollView(child: BoardSettingsSection()),
          ),
        ),
      );
      await tester.tapAndSettle(
        find.byKey(const ValueKey('board-design-selector')),
      );
      await tester.ensureVisible(
        find.byKey(const ValueKey('style-board-blue')),
      );
      await tester.pumpAndSettle();
      await tester.tapAndSettle(find.byKey(const ValueKey('style-board-blue')));
      expect(prefs.value.board, BoardDesign.blue);
      expect(prefs.value.pieces, PieceDesign.cburnett);
      final semantics = tester.ensureSemantics();
      expect(
        tester
            .getSemantics(find.byKey(const ValueKey('style-board-blue')))
            .getSemanticsData()
            .flagsCollection
            .isSelected,
        ui.Tristate.isTrue,
      );
      semantics.dispose();
      await tester.tapAndSettle(find.text('Done'));
      await tester.tapAndSettle(
        find.byKey(const ValueKey('board-piece-selector')),
      );
      await tester.tapAndSettle(
        find.byKey(const ValueKey('style-pieces-merida')),
      );
      expect(prefs.value.board, BoardDesign.blue);
      expect(prefs.value.pieces, PieceDesign.merida);
      await tester.tapAndSettle(find.text('Done'));
      expect(find.text('Blue'), findsOneWidget);
      expect(find.text('Merida'), findsOneWidget);
    },
  );

  for (final locale in AppLocalizations.supportedLocales) {
    testWidgets(
      '${locale.languageCode} selectors fit narrow/landscape at 200% in both themes',
      (tester) async {
        final prefs = controller();
        addTearDown(prefs.dispose);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);
        for (final size in [const Size(320, 640), const Size(640, 320)]) {
          tester.view.physicalSize = size;
          for (final brightness in Brightness.values) {
            for (final pieces in [false, true]) {
              await tester.pumpWidgetAndSettle(
                app(
                  prefs,
                  BoardStylePicker(pieceSets: pieces),
                  locale: locale,
                  scale: 2,
                  brightness: brightness,
                ),
              );
              await tester.drag(
                find.byType(CustomScrollView),
                const Offset(0, -500),
              );
              await tester.pumpAndSettle();
              expect(tester.takeException(), isNull);
            }
          }
        }
      },
    );
  }

  testWidgets('editor and its piece palette follow the same appearance', (
    tester,
  ) async {
    final prefs = controller();
    addTearDown(prefs.dispose);
    await prefs.select(
      const BoardPreferences(
        board: BoardDesign.blue,
        pieces: PieceDesign.chessnut,
        coordinates: false,
      ),
    );
    await tester.pumpWidgetAndSettle(
      app(
        prefs,
        BoardEditorPage(
          onAnalyze: (_) async {},
          initialFen: '4k3/8/8/8/8/8/8/4K3 w - - 0 1',
        ),
      ),
    );
    final settings = tester
        .widget<cg.ChessboardEditor>(find.byType(cg.ChessboardEditor))
        .settings;
    expect(settings.colorScheme, cg.ChessboardColorScheme.blue);
    expect(settings.pieceAssets, PieceDesign.chessnut.assets);
    expect(settings.enableCoordinates, isFalse);
    expect(
      find.byWidgetPredicate(
        (w) =>
            w is Image &&
            w.image is AssetImage &&
            (w.image as AssetImage).assetName.contains('/chessnut/'),
      ),
      findsNWidgets(12),
    );
  });

  testWidgets(
    'switching piece sets bounds decoded renderer images after the repaint',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetDevicePixelRatio);
      cg.ChessgroundImages.instance.clear();
      final prefs = controller();
      addTearDown(prefs.dispose);
      await tester.pumpWidgetAndSettle(
        app(
          prefs,
          Builder(
            builder: (context) => Scaffold(
              body: BoardStylePreview(preferences: boardPreferencesOf(context)),
            ),
          ),
        ),
      );
      final watch = Stopwatch()..start();
      var peak = 0;
      for (final pieces in PieceDesign.values) {
        await prefs.select(prefs.value.copyWith(pieces: pieces));
        await tester.pumpAndSettle();
        await tester.runAsync(cg.ChessgroundImages.instance.ready);
        await tester.pumpAndSettle();
        final cache = cg.ChessgroundImages.instance;
        expect(
          cache.keys.toSet().difference(pieces.assets.values.toSet()),
          isEmpty,
        );
        final bytes = cache.keys
            .map(cache.get)
            .whereType<ui.Image>()
            .fold<int>(0, (sum, img) => sum + img.width * img.height * 4);
        if (bytes > peak) peak = bytes;
      }
      // ignore: avoid_print -- retained performance evidence from this test.
      print(
        'BOARD_STYLE_LOAD ${PieceDesign.values.length} sets: ${watch.elapsedMilliseconds} ms, peak retained RGBA bytes $peak at widget runner DPR 1',
      );
      await tester.pumpWidgetAndSettle(const SizedBox.shrink());
    },
  );
  testWidgets('textured highlight images survive independent aid changes', (
    tester,
  ) async {
    final prefs = controller();
    addTearDown(prefs.dispose);
    await prefs.select(const BoardPreferences(board: BoardDesign.horsey));
    await tester.pumpWidgetAndSettle(
      app(
        prefs,
        Builder(
          builder: (context) => Scaffold(
            body: BoardStylePreview(preferences: boardPreferencesOf(context)),
          ),
        ),
      ),
    );
    final scheme = BoardDesign.horsey.scheme;
    final cache = cg.ChessgroundImages.instance;
    // Prime both fixtures before changing preferences. The static preview
    // needs no selection texture, and frame settling does not finish decoding.
    await tester.runAsync(() async {
      await Future.wait([
        cache.load(scheme.selected.image!),
        cache.load(scheme.lastMove.image!),
      ]);
    });
    final selected = cache.get(scheme.selected.image!);
    final lastMove = cache.get(scheme.lastMove.image!);
    expect(selected, isNotNull);
    expect(lastMove, isNotNull);
    await prefs.select(
      prefs.value.copyWith(coordinates: false, legalMoves: false),
    );
    await tester.pumpAndSettle();
    expect(cache.get(scheme.selected.image!), same(selected));
    expect(cache.get(scheme.lastMove.image!), same(lastMove));
    expect(tester.takeException(), isNull);
    await tester.pumpWidgetAndSettle(const SizedBox.shrink());
  });
}
