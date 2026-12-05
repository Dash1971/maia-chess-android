part of '../main.dart';

typedef PgnCollectionParser = Future<PgnCollection> Function(
  String source, {
  void Function(PgnImportProgress)? onProgress,
});

enum PgnDestination { automatic, analysis, recentGames }

class _PgnParseCanceled implements Exception {
  const _PgnParseCanceled();
}

// Factories are outside UI methods so worker closures capture only parse input.
PgnCollection Function(SendPort) _collectionParser(String source, bool moves) =>
    (port) => PgnCollection._parse(source, port, moves);
(AnalysisSession, NativeTree) Function(SendPort) _sessionParser(
  String source,
) => (_) {
  final parsed = pg.readPgnGame(source, importing: true).game;
  final tree = NativeTree._fromParsedPgn(parsed);
  return (AnalysisSession.fromTree(tree, pgn: parsed.makePgn().trim()), tree);
};

void _runPgnParser<T>((T Function(SendPort), SendPort) request) {
  final (parse, port) = request;
  try {
    Isolate.exit(port, (parse(port),));
  } catch (error, stack) {
    Isolate.exit(port, (error, stack));
  }
}

/// One cancelable owner for both collection and selected-game parse phases.
class _PgnParser {
  bool canceled = false;
  VoidCallback? _cancelActive;

  void cancel() {
    canceled = true;
    _cancelActive?.call();
  }

  Future<T> run<T>(
    T Function(SendPort) parse, {
    void Function(PgnImportProgress)? onProgress,
  }) {
    if (canceled) return Future.error(const _PgnParseCanceled());
    final messages = ReceivePort();
    final result = Completer<T>();
    Isolate? worker;
    _cancelActive = () {
      if (!result.isCompleted) {
        result.completeError(const _PgnParseCanceled());
      }
      worker?.kill(priority: Isolate.immediate);
    };
    final subscription = messages.listen((dynamic message) {
      if (result.isCompleted) return;
      if (message is List<int>) {
        onProgress?.call(PgnImportProgress(message[0], message[1]));
      } else if (message is (T,)) {
        result.complete(message.$1);
      } else if (message is (Object, StackTrace)) {
        result.completeError(message.$1, message.$2);
      } else {
        result.completeError(StateError('PGN parser exited without a result.'));
      }
    });
    unawaited(
      Isolate.spawn(
        _runPgnParser<T>,
        (parse, messages.sendPort),
        onError: messages.sendPort,
        onExit: messages.sendPort,
      ).then(
        (isolate) {
          worker = isolate;
          // Cancellation/result can arrive before the spawn handshake completes.
          if (canceled || result.isCompleted) {
            isolate.kill(priority: Isolate.immediate);
          }
        },
        onError: (Object error, StackTrace stack) {
          if (!result.isCompleted) result.completeError(error, stack);
        },
      ),
    );
    return result.future.whenComplete(() {
      _cancelActive = null;
      worker?.kill(priority: Isolate.immediate);
      messages.close();
      unawaited(subscription.cancel());
    });
  }
}

class PgnFiles {
  static PgnCollectionParser? _testParser;

  @visibleForTesting
  static void setTestParser(PgnCollectionParser? parser) {
    assert(() {
      _testParser = parser;
      return true;
    }());
  }

  static Future<void> export(
    BuildContext context,
    String pgn, {
    bool share = false,
    String? failureMessage,
    bool includeAnalysis = true,
  }) async {
    try {
      if (!includeAnalysis) pgn = await _withoutAnalysis(pgn);
      if (!context.mounted) return;
      final saved = await maiaEngineChannel.invokeMethod<Object>(
        share ? 'sharePgn' : 'savePgnFile',
        {'pgn': pgn, if (share) 'shareTitle': l10n(context).sharePgn},
      );
      if (context.mounted && !share && saved == true) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l10n(context).pgnSaved)));
      }
    } catch (error, stack) {
      unawaited(AppDiagnostics.record('pgn-export', error, stack));
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(failureMessage ?? l10n(context).pgnExportFailed),
          ),
        );
      }
    }
  }

  static Future<String> _withoutAnalysis(String pgn) =>
      Isolate.run(() => PgnAnalysisAnnotations.withoutAnalysis(pgn));

  static Future<void> copyToClipboard(
    State<StatefulWidget> owner,
    String text, {
    bool fen = false,
    bool includeAnalysis = true,
  }) async {
    if (!fen && !includeAnalysis) text = await _withoutAnalysis(text);
    await Clipboard.setData(ClipboardData(text: text));
    if (owner.mounted) {
      ScaffoldMessenger.of(owner.context).showSnackBar(
        SnackBar(
          content: Text(
            fen ? l10n(owner.context).copied : l10n(owner.context).pgnCopied,
          ),
        ),
      );
    }
  }

  static Future<AnalysisSession?> importText(
    BuildContext context,
    String text, {
    PgnDestination destination = PgnDestination.automatic,
    Future<void> Function(AnalysisSession session, NativeTree tree)? onAnalyze,
    Future<void> Function(PgnCollection collection)? onChooseGame,
  }) async {
    if (destination == PgnDestination.analysis && onAnalyze == null) {
      throw ArgumentError('Analysis imports require an analysis handoff.');
    }
    if (!context.mounted) return null;
    final progress = ValueNotifier<double>(0);
    final visible = ValueNotifier<bool>(false);
    final parsing = ValueNotifier<bool>(true);
    final worker = _PgnParser();
    final navigator = Navigator.of(context, rootNavigator: true);
    final route = _PgnProgressRoute(
      visible: visible,
      progress: progress,
      parsing: parsing,
      onCancel: worker.cancel,
      themes: InheritedTheme.capture(from: context, to: navigator.context),
    );
    // Install Cancel/Back ownership immediately; reveal feedback after 300 ms.
    unawaited(navigator.push(route));
    final reveal = Timer(const Duration(milliseconds: 300), route.reveal);
    PgnImportResult? result;
    try {
      final parser = destination == PgnDestination.analysis
          ? null
          : _testParser;
      progress.value = 0;
      final collection = parser != null
          ? await parser(
              text,
              onProgress: (p) => progress.value = p.fraction / 2,
            )
          : await worker.run(
              _collectionParser(text, destination != PgnDestination.analysis),
              onProgress: (p) => progress.value = p.fraction / 2,
            );
      if (worker.canceled || !context.mounted) return null;
      progress.value = 0.5;
      if (destination == PgnDestination.recentGames &&
          collection.games.length > 1) {
        if (!context.mounted) return null;
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (dialog) => AlertDialog(
            scrollable: true,
            title: Text(l10n(dialog).confirmPgnImport(collection.games.length)),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialog, false),
                child: Text(l10n(dialog).cancel),
              ),
              TextButton(
                onPressed: () => Navigator.pop(dialog, true),
                child: Text(l10n(dialog).importAction),
              ),
            ],
          ),
        );
        if (confirmed != true || !context.mounted) return null;
      }
      if (destination == PgnDestination.analysis ||
          (destination == PgnDestination.automatic &&
              collection.games.length == 1)) {
        if (collection.games.length > 1) {
          reveal.cancel();
          if (navigator.mounted && route.isActive) navigator.removeRoute(route);
          if (!context.mounted) return null;
          if (onChooseGame != null) {
            await onChooseGame(collection);
          } else {
            await Navigator.of(context).push<void>(
              MaterialPageRoute(
                builder: (_) =>
                    PgnGamesPage(collection: collection, onAnalyze: onAnalyze!),
              ),
            );
          }
          return null;
        }
        final (session, tree) = await worker.run(
          _sessionParser(collection.games.single),
        );
        progress.value = 1;
        if (onAnalyze != null) {
          reveal.cancel();
          if (navigator.mounted && route.isActive) navigator.removeRoute(route);
          if (context.mounted) await onAnalyze(session, tree);
          return null;
        }
        return session;
      }
      if (!context.mounted) return null;
      parsing.value =
          false; // The atomic archive transaction cannot be canceled.
      result = await ActiveSessionStore.importCollection(
        collection,
        onProgress: (update) => progress.value = 0.5 + update.fraction / 2,
      );
    } on _PgnParseCanceled {
      return null;
    } finally {
      worker.cancel();
      reveal.cancel();
      if (navigator.mounted && route.isActive) navigator.removeRoute(route);
      progress.dispose();
      visible.dispose();
      parsing.dispose();
    }
    if (context.mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              result.duplicates == 0
                  ? l10n(context).pgnCollectionImported(result.imported)
                  : l10n(context).pgnCollectionImportSummary(
                      result.imported,
                      result.duplicates,
                    ),
            ),
          ),
        );
    }
    return null;
  }

  static Future<AnalysisSession?> open(
    BuildContext context, {
    PgnDestination destination = PgnDestination.analysis,
    Future<void> Function(AnalysisSession session, NativeTree tree)? onAnalyze,
    Future<void> Function(PgnCollection collection)? onChooseGame,
  }) async {
    final text = await maiaEngineChannel.invokeMethod<String>('openPgnFile');
    return text == null || !context.mounted
        ? null
        : importText(
            context,
            text,
            destination: destination,
            onAnalyze: onAnalyze,
            onChooseGame: onChooseGame,
          );
  }
}

/// Select a game for analysis without adding the collection to saved games.
class PgnGamesPage extends StatefulWidget {
  const PgnGamesPage({
    required this.collection,
    required this.onAnalyze,
    super.key,
  });
  final PgnCollection collection;
  final Future<void> Function(AnalysisSession session, NativeTree tree)
  onAnalyze;

  @override
  State<PgnGamesPage> createState() => _PgnGamesPageState();
}

class _PgnGamesPageState extends State<PgnGamesPage> {
  String _query = '';
  bool _opening = false;

  String _player(Map<String, String> headers, String color) => [
    if (headers['${color}Title'] case final String title
        when title.isNotEmpty && title != '-')
      title,
    headers[color] ?? '?',
    if (int.tryParse(headers['${color}Elo'] ?? '') case final int rating)
      '($rating)',
  ].join(' ');

  String _players(Map<String, String> headers) =>
      '${_player(headers, 'White')} vs ${_player(headers, 'Black')} '
      '${headers['Result'] ?? ''}';

  String _details(Map<String, String> headers) {
    bool known(String? value) =>
        value != null && value.isNotEmpty && value != '?';
    final event = headers['Event'];
    final round = headers['Round'];
    return [
      if (known(event)) known(round) ? '$event ($round)' : event,
      if (known(headers['Site'])) headers['Site'],
      if (known(headers['Date'])) headers['Date'],
    ].join(' • ');
  }

  Future<void> _openGame(int index) async {
    if (_opening) return;
    setState(() => _opening = true);
    try {
      // Keep this route (and its search/scroll) underneath each analysis.
      // Only the selected game's moves and variations are validated.
      await PgnFiles.importText(
        context,
        widget.collection.games[index],
        destination: PgnDestination.analysis,
        onAnalyze: widget.onAnalyze,
      );
    } catch (error, stack) {
      unawaited(AppDiagnostics.record('pgn-analysis-selection', error, stack));
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l10n(context).pgnLoadFailed)));
      }
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final collection = widget.collection;
    final indices = [
      for (var i = 0; i < collection.games.length; i++)
        if (_query.isEmpty ||
            '${_players(collection.headers[i])} ${collection.headers[i].values.join(' ')}'
                .toLowerCase()
                .contains(_query))
          i,
    ];
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n(context).pgnGameCount(collection.games.length)),
      ),
      body: SafeArea(
        child: Column(
          children: [
            if (collection.games.length > 5)
              Padding(
                padding: const EdgeInsets.all(12),
                child: TextField(
                  key: const ValueKey('pgn-games-search'),
                  decoration: InputDecoration(
                    labelText: MaterialLocalizations.of(context)
                        .searchFieldLabel,
                    prefixIcon: const Icon(Icons.search),
                  ),
                  onChanged: (value) =>
                      setState(() => _query = value.trim().toLowerCase()),
                ),
              ),
            Expanded(
              child: ListView.separated(
                itemCount: indices.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (context, row) {
                  final index = indices[row];
                  final headers = collection.headers[index];
                  final details = _details(headers);
                  return ListTile(
                    key: ValueKey('pgn-game-$index'),
                    leading: Text(displayNumber(context, index + 1)),
                    title: Text(_players(headers)),
                    subtitle: details.isEmpty ? null : Text(details),
                    onTap: _opening ? null : () => _openGame(index),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The transparent route preserves the existing busy guard for quick imports.
/// Revealing it changes only the dialog and dimming, not navigation state.
class _PgnProgressRoute extends RawDialogRoute<void> {
  _PgnProgressRoute({
    required ValueNotifier<bool> visible,
    required ValueNotifier<double> progress,
    required ValueNotifier<bool> parsing,
    required VoidCallback onCancel,
    required CapturedThemes themes,
  }) : _visible = visible,
       _cancel = onCancel,
       super(
         barrierDismissible: false,
         transitionDuration: Duration.zero,
         traversalEdgeBehavior: TraversalEdgeBehavior.closedLoop,
         pageBuilder: (context, _, _) => PopScope(
           canPop: false,
           onPopInvokedWithResult: (didPop, _) {
             if (!didPop && parsing.value) onCancel();
           },
           child: ValueListenableBuilder<bool>(
             valueListenable: visible,
             builder: (context, shown, _) => shown
                 ? themes.wrap(
                     SafeArea(
                       child: AlertDialog(
                         title: Text(l10n(context).pgnImportProgress),
                         actions: [
                           ValueListenableBuilder<bool>(
                             valueListenable: parsing,
                             builder: (context, canCancel, _) => canCancel
                                 ? TextButton(
                                     onPressed: onCancel,
                                     child: Text(l10n(context).cancel),
                                   )
                                 : const SizedBox.shrink(),
                           ),
                         ],
                         content: ValueListenableBuilder<double>(
                           valueListenable: progress,
                           builder: (context, value, _) =>
                               LinearProgressIndicator(
                                 key: const ValueKey('pgn-import-progress'),
                                 value: value,
                                 semanticsLabel: l10n(context)
                                     .pgnImportProgress,
                               ),
                         ),
                       ),
                     ),
                   )
                 : const SizedBox.shrink(),
           ),
         ),
       );

  final ValueNotifier<bool> _visible;
  final VoidCallback _cancel;
  @override
  void dispose() {
    _cancel();
    super.dispose();
  }

  @override
  Color? get barrierColor =>
      _visible.value ? Colors.black54 : Colors.transparent;

  void reveal() {
    if (!isActive) return;
    _visible.value = true;
    changedInternalState();
  }
}

class PgnImportResult {
  const PgnImportResult(this.imported, this.duplicates);
  final int imported;
  final int duplicates;
}

class PgnImportProgress {
  const PgnImportProgress(this.completed, this.total);
  final int completed;
  final int total;
  double get fraction => total == 0 ? 0 : (completed / total).clamp(0, 1);
}

class PgnExportTooLarge implements Exception {
  const PgnExportTooLarge();
}

class PgnExportGameTooLarge implements Exception {
  const PgnExportGameTooLarge();
}

/// Bounded PGN framing shared by archive validation and lazy analysis listing.
/// Comments and variations cannot create game boundaries.
class PgnCollection {
  PgnCollection._(this.games, this.headers);
  final List<String> games;
  final List<Map<String, String>> headers;

  static Future<PgnCollection> parse(
    String source, {
    void Function(PgnImportProgress)? onProgress,
  }) => _parseAsync(source, onProgress, validateMoves: true);

  /// Read headers without replaying any game's moves. Each selected game is
  /// strictly validated before opening; archive import still validates them all.
  static Future<PgnCollection> listForAnalysis(
    String source, {
    void Function(PgnImportProgress)? onProgress,
  }) => _parseAsync(source, onProgress, validateMoves: false);

  static Future<PgnCollection> _parseAsync(
    String source,
    void Function(PgnImportProgress)? onProgress, {
    required bool validateMoves,
  }) {
    onProgress?.call(PgnImportProgress(0, source.length));
    return _PgnParser().run(
      _collectionParser(source, validateMoves),
      onProgress: onProgress,
    );
  }

  static PgnCollection _parse(
    String source,
    SendPort? progress,
    bool validateMoves,
  ) {
    if (source.codeUnits.any(
      (c) => (c < 32 && c != 9 && c != 10 && c != 13) || (c >= 127 && c <= 159),
    )) {
      throw const FormatException('PGN contains binary data.');
    }
    final games = <String>[];
    final headers = <Map<String, String>>[];
    final reports = Stopwatch()..start();
    void report(int end, {bool force = false}) {
      if (progress != null && (force || reports.elapsedMilliseconds >= 40)) {
        progress.send(<int>[end, source.length]);
        reports.reset();
      }
    }

    pg.visitPgnGames(
      source,
      parseMoves: validateMoves,
      importing: true,
      onGame: (parsed) {
        // Ignore non-game footers, but retain real headered empty/FEN games.
        if (!parsed.hasContent) return;
        if (validateMoves) {
          NativeTree._fromParsedPgn(parsed.game);
        }
        games.add(parsed.raw);
        headers.add(Map.unmodifiable(parsed.game.headers));
        report(parsed.endOffset, force: games.length == 1);
      },
      onProgress: report,
    );
    if (games.isEmpty) throw const FormatException('The PGN contains no game.');
    report(source.length, force: true);
    return PgnCollection._(
      List.unmodifiable(games),
      List.unmodifiable(headers),
    );
  }
}

/// Match Android's 5 MiB PGN export limit, including UTF-8 and separators.
/// Imports and individual games use the same 5 MiB limit.
/// Read and validate one game at a time; only the bounded combined PGN is retained.
class RecentGamesPgn {
  static const maxBytes = AnalysisSession.maxPgnBytes;

  static Future<String> export(
    List<String> orderedIds,
    Future<String?> Function(String id) readPgn, {
    bool includeAnalysis = true,
  }) async {
    if (orderedIds.isEmpty || orderedIds.toSet().length != orderedIds.length) {
      throw const FormatException(
        'Expected a nonempty selection of unique games.',
      );
    }
    final output = StringBuffer();
    var bytes = 0;
    for (final id in orderedIds) {
      final source = await readPgn(id);
      if (source == null || source.trim().isEmpty) {
        throw const FormatException(
          'A selected game is missing or unreadable.',
        );
      }
      if (source.length > AnalysisSession.maxPgnBytes ||
          utf8.encode(source).length > AnalysisSession.maxPgnBytes) {
        throw const PgnExportGameTooLarge();
      }
      final game = await Isolate.run(
        () => _singleGame(source, includeAnalysis: includeAnalysis),
      );
      final gameBytes = utf8.encode(game).length;
      if (gameBytes > maxBytes) throw const PgnExportGameTooLarge();
      bytes += gameBytes;
      if (bytes > maxBytes) throw const PgnExportTooLarge();
      output.write(game);
    }
    return output.toString();
  }

  static String _singleGame(String source, {bool includeAnalysis = true}) {
    final text = source.trim();
    // Existing parser checks tokens, starting position and every variation,
    // preserving supported headers, comments, NAGs, clocks and branch structure.
    final normalized = AnalysisSession.fromPgn(text).pgn;
    return '${includeAnalysis ? normalized : PgnAnalysisAnnotations.withoutAnalysis(normalized)}\n\n';
  }
}
