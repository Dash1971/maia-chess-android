part of '../main.dart';

extension EndgameLabels on EndgameKind {
  String label(AppLocalizations s) => switch (this) {
    EndgameKind.pawnWin => s.drillPawnWin,
    EndgameKind.pawnDraw => s.drillPawnDraw,
    EndgameKind.queen => s.drillQueen,
    EndgameKind.queenPieces => s.drillQueenPieces,
    EndgameKind.twoQueens => s.drillTwoQueens,
    EndgameKind.twoQueensPieces => s.drillTwoQueensPieces,
    EndgameKind.queenRook => s.drillQueenRook,
    EndgameKind.twoRooks => s.drillTwoRooks,
    EndgameKind.rook => s.drillRook,
    EndgameKind.bishops => s.drillBishops,
    EndgameKind.bishopKnight => s.drillBishopKnight,
    EndgameKind.twoPawns => s.drillTwoPawns,
    EndgameKind.rookPawn => s.drillRookPawn,
    EndgameKind.rookThreePawns => s.drillRookThreePawns,
    EndgameKind.lucena => s.drillLucena,
    EndgameKind.philidor => s.drillPhilidor,
  };
  String goal(AppLocalizations s) => defending
      ? s.drillDrawGoal
      : optionalPawns || withPieces
      ? s.drillCheckmateGoal
      : s.drillWinGoal;
  String technique(AppLocalizations s) => switch (this) {
    EndgameKind.pawnWin => s.drillTechniquePawnWin,
    EndgameKind.pawnDraw => s.drillTechniquePawnDraw,
    EndgameKind.queen => s.drillTechniqueQueen,
    EndgameKind.queenPieces => s.drillTechniqueQueenPieces,
    EndgameKind.twoQueens => s.drillTechniqueTwoQueens,
    EndgameKind.twoQueensPieces => s.drillTechniqueTwoQueensPieces,
    EndgameKind.twoPawns => s.drillTechniqueTwoPawns,
    EndgameKind.queenRook => s.drillTechniqueQueenRook,
    EndgameKind.twoRooks => s.drillTechniqueTwoRooks,
    EndgameKind.rook => s.drillTechniqueRook,
    EndgameKind.rookPawn => s.drillTechniqueRookPawn,
    EndgameKind.rookThreePawns => s.drillTechniqueRookThreePawns,
    EndgameKind.bishops => s.drillTechniqueBishops,
    EndgameKind.bishopKnight => s.drillTechniqueBishopKnight,
    EndgameKind.lucena => s.drillTechniqueLucena,
    EndgameKind.philidor => s.drillTechniquePhilidor,
  };
}

// Used only when leaving the drill route, not when returning to its setup.
Future<bool> _confirmUnsavedDrillExit(
  BuildContext context,
  EndgameDrillController drill,
) async {
  if (!drill.hasUnsavedChanges) return true;
  final s = l10n(context);
  return await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(s.leaveCurrentGame),
          content: Text(s.drillLeaveUnsaved),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(s.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(s.continueAction),
            ),
          ],
        ),
      ) ??
      false;
}

class EndgameDrillsPage extends StatefulWidget {
  const EndgameDrillsPage({this.controller, super.key});
  final EndgameDrillController? controller;
  @override
  State<EndgameDrillsPage> createState() => _EndgameDrillsPageState();
}

class _EndgameDrillsPageState extends State<EndgameDrillsPage>
    with WidgetsBindingObserver {
  late final EndgameDrillController c =
      widget.controller ?? EndgameDrillController();
  final _seconds = TextEditingController(text: '90'),
      _increment = TextEditingController(text: '0');
  EndgameKind _kind = EndgameKind.pawnWin;
  bool _noPawns = false,
      _setup = true,
      _loading = true,
      _spinner = false,
      _setupError = false,
      _leaving = false;
  int _elo = 1600;
  String _time = '30';
  static const _timePresets = [
    '5',
    '10',
    '15',
    '30',
    '60',
    '120',
    '300',
    '0',
    'custom',
  ];
  final Map<String, Map<String, dynamic>> _times = {};
  Timer? _preparing;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    c.addListener(_changed);
    unawaited(_load());
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_setup && state == AppLifecycleState.paused) c.cancelPreparation();
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _elo = _readMaiaRatingPreference(
        prefs,
        maiaPlayEloPreferenceKey,
        fallback: defaultMaiaPlayElo,
      );
      final raw = prefs.getString('endgameDrillSettingsV1');
      if (raw != null) {
        try {
          final data = jsonDecode(raw) as Map;
          _kind = EndgameKind.values.byName(data['kind'] as String);
          _noPawns = data['noPawns'] == true;
          _elo = _decodeMaiaRating(data['elo']) ?? _elo;
          final times = data['times'];
          if (times is Map) {
            for (final kind in EndgameKind.values) {
              final entry = times[kind.name];
              if (entry is Map) {
                _times[kind.name] = Map<String, dynamic>.from(entry);
              }
            }
          }
        } catch (error, stack) {
          await AppDiagnostics.record('endgame-preferences', error, stack);
        }
      }
      _chooseTime();
      await c.restore();
      if (await c.store.takeUnreadableNotice() && mounted) {
        ActiveSessionStore.showPreservedDataNotice(context);
      }
    } catch (error, stack) {
      await AppDiagnostics.record('endgame-load', error, stack);
    }
    if (mounted) setState(() => _loading = false);
  }

  void _chooseTime() {
    final value = _times[_kind.name];
    final preset = value?['preset'];
    _time = _timePresets.contains(preset)
        ? preset as String
        : '${_kind.defaultSeconds}';
    final sec = value?['seconds'], inc = value?['increment'];
    _seconds.text = sec is int && sec >= 1 && sec <= 3600 ? '$sec' : '90';
    _increment.text = inc is int && inc >= 0 && inc <= 30 ? '$inc' : '0';
  }

  bool get _validTime =>
      _time != 'custom' ||
      ((int.tryParse(_seconds.text) ?? 0) >= 1 &&
          (int.tryParse(_seconds.text) ?? 0) <= 3600 &&
          (int.tryParse(_increment.text) ?? -1) >= 0 &&
          (int.tryParse(_increment.text) ?? 31) <= 30);
  DrillConfig get _selection => DrillConfig(
    kind: _kind,
    noPawns: _kind.optionalPawns && _noPawns,
    elo: _elo,
    seconds: _time == 'custom' ? int.parse(_seconds.text) : int.parse(_time),
    increment: _time == 'custom' ? int.parse(_increment.text) : 0,
  );
  Future<void> _preferences() async {
    _times[_kind.name] = {
      'preset': _time,
      'seconds': int.tryParse(_seconds.text) ?? 90,
      'increment': int.tryParse(_increment.text) ?? 0,
    };
    if (!await (await SharedPreferences.getInstance()).setString(
      'endgameDrillSettingsV1',
      jsonEncode({
        'kind': _kind.name,
        'elo': _elo,
        'noPawns': _noPawns,
        'times': _times,
      }),
    )) {
      throw const FileSystemException('Drill preferences unavailable');
    }
  }

  void _rememberTime() {
    if (_validTime) {
      _times[_kind.name] = {
        'preset': _time,
        'seconds': int.tryParse(_seconds.text) ?? 90,
        'increment': int.tryParse(_increment.text) ?? 0,
      };
    }
  }

  Future<void> _new({bool retry = false, bool fromSetup = false}) async {
    if (c.busy || _loading || (fromSetup && !_validTime)) return;
    _preparing?.cancel();
    _spinner = false;
    _preparing = Timer(const Duration(milliseconds: 300), () {
      if (mounted) setState(() => _spinner = true);
    });
    try {
      if (fromSetup) await _preferences();
      if (!mounted) return;
      _setupError = false;
      final ok = await c.newPosition(
        fromSetup ? _selection : c.config ?? _selection,
        retry: retry,
      );
      if (mounted && ok) setState(() => _setup = false);
    } catch (error, stack) {
      _setupError = true;
      await AppDiagnostics.record('endgame-preferences-save', error, stack);
    } finally {
      _preparing?.cancel();
      if (mounted) setState(() => _spinner = false);
    }
  }

  Future<void> _retryStorage() async {
    final archive = c._archiveRequested;
    if (await c.retryStorage() && mounted) {
      if (archive) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l10n(context).drillSaved)));
      }
    }
  }

  Future<void> _leaveSetup({bool home = false}) async {
    if (_leaving || c.busy) return;
    _leaving = true;
    try {
      // Space may have been freed since the last failed write. Avoid asking
      // about data loss when the latest attempt can now be saved.
      if (c.hasUnsavedChanges) await c.persistGame(c.gameRecord, c.attemptId!);
      if (!mounted || !await _confirmUnsavedDrillExit(context, c) || !mounted) {
        return;
      }
      if (home) {
        Navigator.of(context).popUntil((route) => route.isFirst);
      } else {
        Navigator.of(context).pop();
      }
    } finally {
      _leaving = false;
    }
  }

  Widget _problem() {
    final s = l10n(context);
    final text = switch (c.problem!) {
      DrillProblem.engine => s.maiaErrorPleaseRetry,
      DrillProblem.storage =>
        c.recoveredCheckpoint
            ? s.savedPositionRecoveryLimited
            : c._checkpointError is UnsupportedCastlingSetupException
            ? s.invalidPosition
            : c.unsupportedCheckpoint
            ? s.savedGameVersionUnsupported
            : s.drillStorageError,
      DrillProblem.position => s.drillPositionUnavailable,
    };
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        children: [
          Text(
            text,
            semanticsLabel: text,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
          if (c.problem == DrillProblem.storage)
            TextButton(
              key: const ValueKey('drill-storage-retry'),
              onPressed: c.busy ? null : _retryStorage,
              child: Text(s.retry),
            ),
        ],
      ),
    );
  }

  Widget _setupView() {
    final s = l10n(context);
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final form = Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (c.problem != null) _problem(),
                  if (_setupError) Text(s.drillStorageError),
                  DropdownButtonFormField<EndgameKind>(
                    key: ValueKey(_kind),
                    initialValue: _kind,
                    isExpanded: true,
                    itemHeight: null,
                    selectedItemBuilder: (context) => [
                      for (final kind in EndgameKind.values)
                        Text(kind.label(s), softWrap: true),
                    ],
                    decoration: InputDecoration(
                      labelText: s.drill,
                      constraints: const BoxConstraints(minHeight: 64),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 18,
                      ),
                    ),
                    items: [
                      for (final kind in EndgameKind.values)
                        DropdownMenuItem(
                          value: kind,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(minHeight: 56),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              child: Align(
                                alignment: AlignmentDirectional.centerStart,
                                child: Text(kind.label(s), softWrap: true),
                              ),
                            ),
                          ),
                        ),
                    ],
                    onChanged: c.busy
                        ? null
                        : (value) {
                            if (value != null) {
                              setState(() {
                                _rememberTime();
                                _kind = value;
                                _chooseTime();
                              });
                            }
                          },
                  ),
                  const SizedBox(height: 20),
                  Semantics(
                    label: s.drillTechnique,
                    child: Container(
                      key: const ValueKey('drill-technique'),
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Theme.of(context)
                            .colorScheme
                            .surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Icon(Icons.flag_outlined),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  _kind.goal(s),
                                  style: Theme.of(context).textTheme.titleSmall,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(_kind.technique(s)),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(s.drillRatingValue(displayNumber(context, _elo))),
                  Slider(
                    value: _elo.toDouble(),
                    min: 600,
                    max: 2600,
                    divisions: 20,
                    label: 'Maia $_elo',
                    onChanged: c.busy
                        ? null
                        : (v) => setState(() => _elo = v.round()),
                  ),
                  if (_kind.optionalPawns)
                    SwitchListTile(
                      key: const ValueKey('drill-include-pawns'),
                      contentPadding: EdgeInsets.zero,
                      value: !_noPawns,
                      title: Text(s.drillIncludePawns),
                      onChanged: c.busy
                          ? null
                          : (value) => setState(() => _noPawns = !value),
                    ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    key: ValueKey('time-$_kind-$_time'),
                    isExpanded: true,
                    initialValue: _time,
                    decoration: InputDecoration(labelText: s.timeControl),
                    items: [
                      for (final value in _timePresets)
                        DropdownMenuItem(
                          value: value,
                          child: Text(
                            value == '0'
                                ? s.unlimited
                                : value == 'custom'
                                ? s.custom
                                : '${int.parse(value) ~/ 60}:${(int.parse(value) % 60).toString().padLeft(2, '0')}',
                          ),
                        ),
                    ],
                    onChanged: c.busy
                        ? null
                        : (v) => setState(() => _time = v!),
                  ),
                  if (_time == 'custom') ...[
                    const SizedBox(height: 16),
                    TextField(
                      controller: _seconds,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: s.drillInitialTimeSeconds,
                      ),
                      onChanged: (_) => setState(() {}),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _increment,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: '${s.increment} (${s.seconds})',
                      ),
                      onChanged: (_) => setState(() {}),
                    ),
                    if (!_validTime)
                      Text(
                        s.drillTimeInvalid,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                  ],
                  if (_time != '0') ...[
                    const SizedBox(height: 12),
                    Text(
                      s.drillClockSummary,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ],
              ),
            );
            final actions = Padding(
              key: const ValueKey('drill-setup-actions'),
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (c.hasAttempt && !c.finished)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 48),
                        ),
                        onPressed: c.busy
                            ? null
                            : () async {
                                if (mounted && c.problem == null) {
                                  setState(() => _setup = false);
                                }
                              },
                        child: Text(s.drillResume),
                      ),
                    ),
                  FilledButton(
                    key: const ValueKey('start-drill'),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 48),
                    ),
                    onPressed: c.busy || !_validTime
                        ? null
                        : () => _new(fromSetup: true),
                    child: _spinner
                        ? const SizedBox.square(
                            dimension: 24,
                            child: CircularProgressIndicator(),
                          )
                        : Text(s.play),
                  ),
                  if (c.busy)
                    TextButton(
                      onPressed: c.cancelPreparation,
                      child: Text(s.cancel),
                    ),
                ],
              ),
            );
            // Keep actions at the bottom when there is room. A short landscape
            // viewport or the keyboard can instead scroll the whole native form.
            if (constraints.maxHeight <
                160 + MediaQuery.textScalerOf(context).scale(80)) {
              return SingleChildScrollView(
                child: Column(children: [form, actions]),
              );
            }
            return Column(
              children: [
                Expanded(child: SingleChildScrollView(child: form)),
                actions,
              ],
            );
          },
        ),
      ),
    );
  }

  Future<void> _showPracticeTips() async {
    final s = l10n(context);
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(s.drillPracticeTips),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(s.drillPracticeMaster),
              const SizedBox(height: 16),
              Text(s.drillPracticeRepetition),
              const SizedBox(height: 16),
              Text(s.drillPracticePremoves),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(s.close),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_loading && !_setup && c.hasAttempt) {
      return GamePage(
        key: const ValueKey('drill-game'),
        drill: c,
        onDrillExit: (home) {
          if (!mounted) return;
          setState(() => _setup = true);
          if (home) Navigator.of(context).popUntil((route) => route.isFirst);
        },
        maiaEvaluator: c.evaluator == null
            ? null
            : (history, elo) async {
                final values = await c.evaluator!(history, elo);
                if (values == null) throw StateError('Maia unavailable');
                return values;
              },
        clockFactory: c.clockFactory,
        humanTimingRandom: c.timingRandom,
      );
    }
    return PopScope(
      canPop: (!c.busy || c.preparationCancelled) && !c.hasUnsavedChanges,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (c.busy) {
          c.cancelPreparation();
        } else {
          unawaited(_leaveSetup());
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(l10n(context).endgameDrills),
          leading: IconButton(
            key: const ValueKey('drill-setup-home'),
            tooltip: l10n(context).home,
            icon: const Icon(Icons.home_outlined),
            onPressed: c.busy ? null : () => _leaveSetup(home: true),
          ),
          actions: [
            IconButton(
              key: const ValueKey('drill-practice-tips'),
              tooltip: l10n(context).drillPracticeTips,
              icon: const Icon(Icons.info_outline),
              onPressed: _showPracticeTips,
            ),
          ],
        ),
        body: SafeArea(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _setupView(),
        ),
      ),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _preparing?.cancel();
    c.removeListener(_changed);
    _seconds.dispose();
    _increment.dispose();
    if (widget.controller == null) c.dispose();
    super.dispose();
  }
}

class _DrillResultDialog extends StatefulWidget {
  const _DrillResultDialog({
    required this.title,
    required this.drillName,
    required this.moves,
    required this.success,
  });
  final String title, drillName;
  final int moves;
  final bool success;
  @override
  State<_DrillResultDialog> createState() => _DrillResultDialogState();
}

class _DrillResultDialogState extends State<_DrillResultDialog> {
  bool _actionsVisible = false;
  late final Timer _reveal;
  @override
  void initState() {
    super.initState();
    _reveal = Timer(const Duration(milliseconds: 1500), () {
      setState(() => _actionsVisible = true);
    });
  }

  @override
  void dispose() {
    _reveal.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = l10n(context);
    Widget secondary(String action, IconData icon, String label) => Expanded(
      child: TextButton(
        onPressed: () => Navigator.pop(context, action),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon),
            const SizedBox(height: 4),
            Text(label, textAlign: TextAlign.center),
          ],
        ),
      ),
    );

    return AlertDialog(
      key: const ValueKey('game-conclusion-dialog'),
      scrollable: true,
      title: Row(
        children: [
          Icon(
            widget.success ? Icons.emoji_events_outlined : Icons.flag_outlined,
            color: widget.success
                ? Theme.of(context).colorScheme.primary
                : Theme.of(context).colorScheme.onSurfaceVariant,
          ),
          const SizedBox(width: 12),
          Expanded(child: Text(widget.title)),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('${widget.drillName} · ${s.drillMoveCount(widget.moves)}'),
          const SizedBox(height: 20),
          // Reserve the actions' space without showing or exposing them
          // to touch, keyboard or screen readers before the pause ends.
          Visibility(
            visible: _actionsVisible,
            maintainSize: true,
            maintainState: true,
            maintainAnimation: true,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.pop(context, 'retry'),
                          child: Text(s.retry, textAlign: TextAlign.center),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: FilledButton(
                          onPressed: () => Navigator.pop(context, 'new'),
                          child: Text(
                            s.drillNewPosition,
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                const Divider(),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    secondary(
                      'analysis',
                      Icons.analytics_outlined,
                      s.analysisBoard,
                    ),
                    secondary('save', Icons.save_outlined, s.drillSaveGame),
                    secondary('menu', Icons.list, s.drillReturnToMenu),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
