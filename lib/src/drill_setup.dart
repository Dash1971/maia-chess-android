part of '../main.dart';

String drillSideLabel(BuildContext context, PlayerSide side) => switch (side) {
  PlayerSide.white => l10n(context).white,
  PlayerSide.black => l10n(context).black,
  PlayerSide.random => l10n(context).random,
};

String drillCategoryLabel(BuildContext context, String id, String fallback) =>
    switch (id) {
      'queen-endgames' => l10n(context).drillQueenEndgames,
      'rook-endgames' => l10n(context).drillRookEndgames,
      'bishop-endgames' => l10n(context).drillBishopEndgames,
      'knight-endgames' => l10n(context).drillKnightEndgames,
      'king-pawn-endgames' => l10n(context).drillPawnEndgames,
      _ => fallback,
    };

String drillTraitLabel(BuildContext context, EndgameTrait trait) =>
    switch (trait) {
      EndgameTrait.multiPawnsEach => l10n(context).drillTraitMultiPawns,
      EndgameTrait.noPawns => l10n(context).drillTraitNoPawns,
      EndgameTrait.onePawnEach => l10n(context).drillTraitOnePawnEach,
      EndgameTrait.onePawnTotal => l10n(context).drillTraitOnePawnTotal,
      EndgameTrait.philidor => l10n(context).drillTraitPhilidor,
      EndgameTrait.lucena => l10n(context).drillTraitLucena,
    };

String drillMotifLabel(BuildContext context, String code) {
  final material = drillMaterialLabel(code);
  if (material != null) return material;
  final pawns = drillPawnMotif(code);
  if (pawns == null) return code;
  final flank = pawns.flank
      ? l10n(context).drillPawnsFlank
      : l10n(context).drillPawnsNoFlank;
  final balance = switch (pawns.balance) {
    'majority' => l10n(context).drillPawnsMajority,
    'minority' => l10n(context).drillPawnsMinority,
    _ => l10n(context).drillPawnsBalanced,
  };
  return '$flank · $balance';
}

String drillTitle(
  BuildContext context,
  DrillSelection selection,
  DrillCatalog? catalog,
) => switch (selection.kind) {
  DrillKind.opening => selection.openingName ?? l10n(context).drillOpenings,
  DrillKind.custom => l10n(context).drillCustomPosition,
  DrillKind.endgame => drillCategoryLabel(
    context,
    selection.endgameCategory ?? '',
    catalog?.endgameCategory(selection.endgameCategory ?? '')?.name ??
        l10n(context).drillEndgames,
  ),
};

String? drillSubtitle(BuildContext context, DrillSelection selection) =>
    switch (selection.kind) {
      DrillKind.opening =>
        selection.variationName ?? l10n(context).drillMainLine,
      DrillKind.custom => null,
      DrillKind.endgame => [
        selection.endgameMotif == null
            ? l10n(context).drillAllPositions
            : drillMotifLabel(context, selection.endgameMotif!),
        selection.endgameTraits
            .map((trait) => drillTraitLabel(context, trait))
            .join(', '),
      ].join(' · '),
    };

String drillMovesCompact(BuildContext context, int? target) => target == null
    ? l10n(context).drillMovesCompactUnlimited
    : l10n(context).drillMovesCompact(displayNumber(context, target));

String drillSettingsSummary(BuildContext context, DrillSelection selection) =>
    [
      selection.kind == DrillKind.endgame
          ? l10n(context).drillSideToMove
          : drillSideLabel(context, selection.side),
      'Maia ${displayNumber(context, selection.elo)}',
      drillMovesCompact(context, selection.targetMoves),
      if (selection.kind == DrillKind.endgame)
        l10n(
          context,
        ).drillPositionsCompact(displayNumber(context, selection.positionCount)),
    ].join(' · ');

/// Moves-per-drill slider. The last stop means "until the game ends".
class DrillTargetSlider extends StatelessWidget {
  const DrillTargetSlider({
    required this.value,
    required this.onChanged,
    super.key,
  });

  final int? value;
  final ValueChanged<int?> onChanged;

  @override
  Widget build(BuildContext context) {
    const unlimitedStop = drillMaximumTargetMoves + 1;
    final current = value ?? unlimitedStop;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          value == null
              ? l10n(context).drillMovesUnlimited
              : l10n(context).drillMovesValue(displayNumber(context, value!)),
        ),
        Slider(
          key: const ValueKey('drill-target-moves'),
          min: 1,
          max: unlimitedStop.toDouble(),
          divisions: unlimitedStop - 1,
          value: current.toDouble(),
          label: value == null
              ? l10n(context).unlimited
              : displayNumber(context, value!),
          onChanged: (next) {
            final rounded = next.round();
            onChanged(rounded >= unlimitedStop ? null : rounded);
          },
        ),
      ],
    );
  }
}

class DrillRatingSlider extends StatelessWidget {
  const DrillRatingSlider({
    required this.value,
    required this.onChanged,
    super.key,
  });

  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(l10n(context).playRatingValue(displayNumber(context, value))),
      Slider(
        key: const ValueKey('drill-maia-rating'),
        min: maiaMinimumRating.toDouble(),
        max: maiaMaximumRating.toDouble(),
        divisions: maiaRatingDivisions,
        value: value.toDouble(),
        label: displayNumber(context, value),
        onChanged: (next) => onChanged(normalizeMaiaRating(next.round())),
      ),
    ],
  );
}

class DrillSideSelector extends StatelessWidget {
  const DrillSideSelector({
    required this.value,
    required this.onChanged,
    super.key,
  });

  final PlayerSide value;
  final ValueChanged<PlayerSide> onChanged;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(l10n(context).yourSide),
      const SizedBox(height: 8),
      SegmentedButton<PlayerSide>(
        key: const ValueKey('drill-side'),
        segments: [
          for (final side in PlayerSide.values)
            ButtonSegment(
              value: side,
              label: Text(
                drillSideLabel(context, side),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
        ],
        selected: {value},
        showSelectedIcon: false,
        onSelectionChanged: (selected) => onChanged(selected.first),
      ),
    ],
  );
}

class DrillsPage extends StatefulWidget {
  const DrillsPage({super.key});

  @override
  State<DrillsPage> createState() => _DrillsPageState();
}

enum _DrillSource { openings, endgames, custom }

class _DrillsPageState extends State<DrillsPage> {
  DrillCatalog? _catalog;
  bool _loadFailed = false;
  List<DrillSelection> _queue = [];
  List<DrillPreset> _presets = [];
  DrillDefaults _defaults = const DrillDefaults();
  _DrillSource _source = _DrillSource.openings;
  String _search = '';
  final _customController = TextEditingController();
  String? _customError;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void dispose() {
    _customController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    // initState calls this too, where setState is not allowed.
    if (_loadFailed) setState(() => _loadFailed = false);
    try {
      final results = await Future.wait<Object>([
        DrillCatalog.load(),
        DrillStore.readQueue(),
        DrillStore.readDefaults(),
        DrillStore.readPresets(),
      ]);
      if (!mounted) return;
      setState(() {
        _catalog = results[0] as DrillCatalog;
        _queue = [...results[1] as List<DrillSelection>];
        _defaults = results[2] as DrillDefaults;
        _presets = [...results[3] as List<DrillPreset>];
      });
    } catch (error, stackTrace) {
      unawaited(AppDiagnostics.record('drill-load', error, stackTrace));
      if (mounted) setState(() => _loadFailed = true);
    }
  }

  void _persist(Future<void> Function() write, String label) {
    unawaited(
      write().catchError(
        (Object error, StackTrace stackTrace) =>
            AppDiagnostics.record('drill-write:$label', error, stackTrace),
      ),
    );
  }

  void _setQueue(List<DrillSelection> queue) {
    setState(() => _queue = queue);
    final saved = List<DrillSelection>.unmodifiable(queue);
    _persist(() => DrillStore.writeQueue(saved), 'queue');
  }

  void _setDefaults(DrillDefaults defaults) {
    setState(() => _defaults = defaults);
    _persist(() => DrillStore.writeDefaults(defaults), 'defaults');
  }

  void _add(DrillSelection selection) {
    if (_queue.contains(selection)) return;
    if (_queue.length >= drillMaximumQueue) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            l10n(
              context,
            ).drillQueueFull(displayNumber(context, drillMaximumQueue)),
          ),
        ),
      );
      return;
    }
    _setQueue([..._queue, selection]);
  }

  void _toggleLine(DrillOpeningLine line) {
    final queued = _queue.where((item) => item.lineId == line.id).toList();
    if (queued.isNotEmpty) {
      _setQueue([
        for (final item in _queue)
          if (item.lineId != line.id) item,
      ]);
      return;
    }
    _add(
      DrillSelection(
        kind: DrillKind.opening,
        elo: _defaults.elo,
        side: _defaults.side,
        targetMoves: _defaults.targetMoves,
        lineId: line.id,
        openingName: line.openingName,
        variationName: line.variationName,
        pgn: line.pgn,
      ),
    );
  }

  Future<void> _addEndgame(
    DrillEndgameCategory category,
    DrillEndgameMotif? motif,
  ) async {
    final available = motif?.traits ?? category.traits;
    final result = await showDialog<({List<EndgameTrait> traits, int count})>(
      context: context,
      builder: (context) => _EndgameDrillDialog(
        title: motif == null
            ? drillCategoryLabel(context, category.id, category.name)
            : drillMotifLabel(context, motif.code),
        available: available,
        initialCount: _defaults.positionCount,
      ),
    );
    if (result == null || !mounted) return;
    if (result.count != _defaults.positionCount) {
      _setDefaults(
        DrillDefaults(
          side: _defaults.side,
          elo: _defaults.elo,
          targetMoves: _defaults.targetMoves,
          positionCount: result.count,
        ),
      );
    }
    _add(
      DrillSelection(
        kind: DrillKind.endgame,
        elo: _defaults.elo,
        // Endgames always play the side to move; side is stored for presets.
        side: PlayerSide.white,
        targetMoves: _defaults.targetMoves,
        endgameCategory: category.id,
        endgameMotif: motif?.code,
        endgameTraits: List.unmodifiable(result.traits),
        positionCount: result.count,
      ),
    );
  }

  AnalysisSession? _parseCustom(String text) {
    final value = text.trim();
    if (value.isEmpty) return null;
    final fields = value.split(RegExp(r'\s+'));
    final looksLikeFen =
        fields.isNotEmpty &&
        fields.first.split('/').length == 8 &&
        fields.length >= 2 &&
        fields.length <= 6 &&
        !value.contains('[') &&
        !value.contains('.');
    try {
      if (looksLikeFen) {
        final completed = [
          ...fields,
          ...['-', '-', '0', '1'].skip(fields.length - 2),
        ].take(6).join(' ');
        return AnalysisSession.fromFen(completed);
      }
      return AnalysisSession.fromPgn(value);
    } catch (_) {
      return null;
    }
  }

  void _addCustom() {
    final session = _parseCustom(_customController.text);
    if (session == null ||
        chess.Chess.fromFEN(session.positions.last).game_over) {
      setState(() => _customError = l10n(context).drillCustomInvalid);
      return;
    }
    setState(() => _customError = null);
    _customController.clear();
    _add(
      DrillSelection(
        kind: DrillKind.custom,
        elo: _defaults.elo,
        side: _defaults.side,
        targetMoves: _defaults.targetMoves,
        pgn: session.pgn,
      ),
    );
  }

  Future<void> _editCustomOnBoard() async {
    final current = _parseCustom(_customController.text);
    final fen = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => BoardEditorPage(
          initialFen:
              current?.positions.last ?? chess.Chess.DEFAULT_POSITION,
        ),
      ),
    );
    if (fen == null || !mounted) return;
    setState(() {
      _customController.text = fen;
      _customError = null;
    });
  }

  Future<void> _editQueued(int index) async {
    final updated = await showDialog<DrillSelection>(
      context: context,
      builder: (context) => _DrillSelectionDialog(selection: _queue[index]),
    );
    if (updated == null || !mounted) return;
    final next = [..._queue];
    next[index] = updated;
    _setQueue(next);
  }

  Future<void> _start() async {
    final catalog = _catalog;
    if (catalog == null || _queue.isEmpty) return;
    final instances = expandDrillSelections(_queue, catalog);
    if (instances.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(l10n(context).drillNoPlayable)));
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => DrillSessionPage(instances: instances, catalog: catalog),
      ),
    );
  }

  Future<void> _showPresets() async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheet) => StatefulBuilder(
        builder: (sheet, setSheetState) => SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(sheet).height * 0.7,
            ),
            child: ListView(
              shrinkWrap: true,
              children: [
                ListTile(
                  title: Text(
                    l10n(sheet).drillPresets,
                    style: Theme.of(sheet).textTheme.titleMedium,
                  ),
                ),
                ListTile(
                  key: const ValueKey('drill-save-preset'),
                  leading: const Icon(Icons.bookmark_add_outlined),
                  title: Text(l10n(sheet).drillSavePreset),
                  enabled: _queue.isNotEmpty,
                  onTap: () async {
                    final saved = await _savePreset();
                    if (saved && sheet.mounted) setSheetState(() {});
                  },
                ),
                const Divider(),
                if (_presets.isEmpty)
                  ListTile(title: Text(l10n(sheet).drillNoPresets)),
                for (final (index, preset) in _presets.indexed)
                  ListTile(
                    leading: const Icon(Icons.bookmark_outline),
                    title: Text(preset.name),
                    subtitle: Text(
                      l10n(sheet).drillSelectedCount(
                        displayNumber(sheet, preset.selections.length),
                      ),
                    ),
                    onTap: () {
                      _setQueue([...preset.selections]);
                      Navigator.pop(sheet);
                    },
                    trailing: IconButton(
                      tooltip: l10n(sheet).deleteAction,
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () {
                        final next = [..._presets]..removeAt(index);
                        setState(() => _presets = next);
                        setSheetState(() {});
                        _persist(
                          () => DrillStore.writePresets(next),
                          'presets',
                        );
                      },
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<bool> _savePreset() async {
    final name = await showDialog<String>(
      context: context,
      builder: (context) => _PresetNameDialog(),
    );
    final trimmed = name?.trim() ?? '';
    if (trimmed.isEmpty || !mounted) return false;
    final next = [
      DrillPreset(name: trimmed, selections: List.unmodifiable(_queue)),
      for (final preset in _presets)
        if (preset.name != trimmed) preset,
    ].take(drillMaximumPresets).toList();
    setState(() => _presets = next);
    _persist(() => DrillStore.writePresets(next), 'presets');
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final catalog = _catalog;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n(context).drills),
        actions: [
          IconButton(
            key: const ValueKey('drill-presets'),
            tooltip: l10n(context).drillPresets,
            onPressed: catalog == null ? null : _showPresets,
            icon: const Icon(Icons.bookmarks_outlined),
          ),
          IconButton(
            key: const ValueKey('drill-history'),
            tooltip: l10n(context).drillHistory,
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const DrillHistoryPage()),
            ),
            icon: const Icon(Icons.history),
          ),
        ],
      ),
      bottomNavigationBar: catalog == null
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: FilledButton.icon(
                  key: const ValueKey('drill-start'),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(52),
                  ),
                  onPressed: _queue.isEmpty ? null : _start,
                  icon: const Icon(Icons.play_arrow),
                  label: Text(
                    l10n(
                      context,
                    ).drillStart(displayNumber(context, _queue.length)),
                  ),
                ),
              ),
            ),
      body: SafeArea(
        child: catalog == null
            ? Center(
                child: _loadFailed
                    ? Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(l10n(context).drillLoadFailed),
                          const SizedBox(height: 12),
                          OutlinedButton(
                            onPressed: _load,
                            child: Text(l10n(context).retry),
                          ),
                        ],
                      )
                    : const CircularProgressIndicator(),
              )
            : Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 720),
                  child: ListView(
                    key: const ValueKey('drill-setup-list'),
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
                    children: [
                      _settingsCard(),
                      const SizedBox(height: 8),
                      _queueCard(catalog),
                      const SizedBox(height: 8),
                      _sourceCard(catalog),
                    ],
                  ),
                ),
              ),
      ),
    );
  }

  Widget _settingsCard() => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n(context).drillSettings,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 4),
          Text(
            l10n(context).drillSettingsHelp,
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 12),
          DrillSideSelector(
            value: _defaults.side,
            onChanged: (side) => _setDefaults(
              DrillDefaults(
                side: side,
                elo: _defaults.elo,
                targetMoves: _defaults.targetMoves,
                positionCount: _defaults.positionCount,
              ),
            ),
          ),
          const SizedBox(height: 12),
          DrillRatingSlider(
            value: _defaults.elo,
            onChanged: (elo) => _setDefaults(
              DrillDefaults(
                side: _defaults.side,
                elo: elo,
                targetMoves: _defaults.targetMoves,
                positionCount: _defaults.positionCount,
              ),
            ),
          ),
          DrillTargetSlider(
            value: _defaults.targetMoves,
            onChanged: (target) => _setDefaults(
              DrillDefaults(
                side: _defaults.side,
                elo: _defaults.elo,
                targetMoves: target,
                positionCount: _defaults.positionCount,
              ),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _queueCard(DrillCatalog catalog) => Card(
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ListTile(
            title: Text(
              l10n(
                context,
              ).drillSelectedCount(displayNumber(context, _queue.length)),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            trailing: _queue.isEmpty
                ? null
                : TextButton(
                    key: const ValueKey('drill-clear-queue'),
                    onPressed: () => _setQueue([]),
                    child: Text(l10n(context).drillClearAll),
                  ),
          ),
          if (_queue.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(
                l10n(context).drillQueueEmpty,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          for (final (index, selection) in _queue.indexed)
            ListTile(
              key: ValueKey('drill-queued-$index'),
              title: Text(drillTitle(context, selection, catalog)),
              subtitle: Text(
                [
                  if (drillSubtitle(context, selection) case final subtitle?)
                    subtitle,
                  drillSettingsSummary(context, selection),
                ].join('\n'),
              ),
              isThreeLine: drillSubtitle(context, selection) != null,
              onTap: () => _editQueued(index),
              trailing: IconButton(
                tooltip: l10n(context).deleteAction,
                icon: const Icon(Icons.remove_circle_outline),
                onPressed: () => _setQueue([..._queue]..removeAt(index)),
              ),
            ),
        ],
      ),
    ),
  );

  Widget _sourceCard(DrillCatalog catalog) => Card(
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: SegmentedButton<_DrillSource>(
              key: const ValueKey('drill-source'),
              showSelectedIcon: false,
              segments: [
                ButtonSegment(
                  value: _DrillSource.openings,
                  label: Text(
                    l10n(context).drillOpenings,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                ButtonSegment(
                  value: _DrillSource.endgames,
                  label: Text(
                    l10n(context).drillEndgames,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                ButtonSegment(
                  value: _DrillSource.custom,
                  label: Text(
                    l10n(context).drillCustom,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
              selected: {_source},
              onSelectionChanged: (selected) =>
                  setState(() => _source = selected.first),
            ),
          ),
          const SizedBox(height: 8),
          ...switch (_source) {
            _DrillSource.openings => _openingList(catalog),
            _DrillSource.endgames => _endgameList(catalog),
            _DrillSource.custom => _customEntry(),
          },
        ],
      ),
    ),
  );

  List<Widget> _openingList(DrillCatalog catalog) {
    final query = _search.trim().toLowerCase();
    bool matches(String? text) =>
        text != null && text.toLowerCase().contains(query);
    final queued = {
      for (final item in _queue)
        if (item.lineId != null) item.lineId!,
    };
    return [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        child: TextField(
          key: const ValueKey('drill-opening-search'),
          decoration: InputDecoration(
            prefixIcon: const Icon(Icons.search),
            hintText: l10n(context).drillSearchOpenings,
            border: const OutlineInputBorder(),
            isDense: true,
          ),
          onChanged: (value) => setState(() => _search = value),
        ),
      ),
      for (final opening in catalog.openings)
        if (query.isEmpty ||
            matches(opening.name) ||
            opening.variations.any((line) => matches(line.variationName)))
          ExpansionTile(
            key: ValueKey('drill-opening-${opening.id}-${query.isNotEmpty}'),
            initiallyExpanded: query.isNotEmpty,
            title: Text(opening.name),
            subtitle: Text(
              l10n(context).drillLineCount(
                displayNumber(context, opening.lines.length),
              ),
            ),
            children: [
              for (final line in opening.lines)
                if (query.isEmpty ||
                    matches(opening.name) ||
                    matches(line.variationName))
                  ListTile(
                    key: ValueKey('drill-line-${line.id}'),
                    contentPadding: const EdgeInsetsDirectional.only(
                      start: 32,
                      end: 16,
                    ),
                    title: Text(
                      line.variationName ?? l10n(context).drillMainLine,
                    ),
                    subtitle: Text(
                      line.pgn,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: Icon(
                      queued.contains(line.id)
                          ? Icons.check_circle
                          : Icons.add_circle_outline,
                      color: queued.contains(line.id)
                          ? Theme.of(context).colorScheme.primary
                          : null,
                    ),
                    selected: queued.contains(line.id),
                    onTap: () => _toggleLine(line),
                  ),
            ],
          ),
    ];
  }

  List<Widget> _endgameList(DrillCatalog catalog) => [
    for (final category in catalog.endgames)
      ExpansionTile(
        key: ValueKey('drill-endgame-${category.id}'),
        title: Text(drillCategoryLabel(context, category.id, category.name)),
        children: [
          ListTile(
            contentPadding: const EdgeInsetsDirectional.only(
              start: 32,
              end: 16,
            ),
            title: Text(l10n(context).drillAllPositions),
            trailing: const Icon(Icons.add_circle_outline),
            onTap: () => _addEndgame(category, null),
          ),
          for (final motif in category.motifs)
            ListTile(
              key: ValueKey('drill-motif-${category.id}-${motif.code}'),
              contentPadding: const EdgeInsetsDirectional.only(
                start: 32,
                end: 16,
              ),
              title: Text(drillMotifLabel(context, motif.code)),
              subtitle: Text(
                motif.traits
                    .map((trait) => drillTraitLabel(context, trait))
                    .join(', '),
              ),
              trailing: const Icon(Icons.add_circle_outline),
              onTap: () => _addEndgame(category, motif),
            ),
        ],
      ),
  ];

  List<Widget> _customEntry() => [
    Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n(context).drillCustomHelp,
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 8),
          TextField(
            key: const ValueKey('drill-custom-input'),
            controller: _customController,
            minLines: 2,
            maxLines: 6,
            decoration: InputDecoration(
              labelText: l10n(context).drillCustomInput,
              errorText: _customError,
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            alignment: WrapAlignment.end,
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                key: const ValueKey('drill-custom-board'),
                onPressed: _editCustomOnBoard,
                icon: const Icon(Icons.edit_outlined),
                label: Text(l10n(context).editBoard),
              ),
              FilledButton.tonalIcon(
                key: const ValueKey('drill-custom-add'),
                onPressed: _addCustom,
                icon: const Icon(Icons.add),
                label: Text(l10n(context).drillAdd),
              ),
            ],
          ),
        ],
      ),
    ),
  ];
}

class _EndgameDrillDialog extends StatefulWidget {
  const _EndgameDrillDialog({
    required this.title,
    required this.available,
    required this.initialCount,
  });

  final String title;
  final List<EndgameTrait> available;
  final int initialCount;

  @override
  State<_EndgameDrillDialog> createState() => _EndgameDrillDialogState();
}

class _EndgameDrillDialogState extends State<_EndgameDrillDialog> {
  late final Set<EndgameTrait> _traits = {...widget.available};
  late int _count = widget.initialCount;

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: Text(widget.title),
    content: SizedBox(
      width: 400,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l10n(context).drillPositionTypes),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final trait in widget.available)
                FilterChip(
                  key: ValueKey('drill-trait-${trait.key}'),
                  label: Text(drillTraitLabel(context, trait)),
                  selected: _traits.contains(trait),
                  onSelected: (selected) => setState(() {
                    if (selected) {
                      _traits.add(trait);
                    } else {
                      _traits.remove(trait);
                    }
                  }),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Text(l10n(context).drillPositionsValue(displayNumber(context, _count))),
          Slider(
            key: const ValueKey('drill-position-count'),
            min: 1,
            max: drillMaximumEndgamePositions.toDouble(),
            divisions: drillMaximumEndgamePositions - 1,
            value: _count.toDouble(),
            label: displayNumber(context, _count),
            onChanged: (value) => setState(() => _count = value.round()),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(l10n(context).cancel),
      ),
      FilledButton(
        key: const ValueKey('drill-endgame-add'),
        onPressed: _traits.isEmpty
            ? null
            : () => Navigator.pop(context, (
                traits: [
                  for (final trait in widget.available)
                    if (_traits.contains(trait)) trait,
                ],
                count: _count,
              )),
        child: Text(l10n(context).drillAdd),
      ),
    ],
  );
}

class _DrillSelectionDialog extends StatefulWidget {
  const _DrillSelectionDialog({required this.selection});

  final DrillSelection selection;

  @override
  State<_DrillSelectionDialog> createState() => _DrillSelectionDialogState();
}

class _DrillSelectionDialogState extends State<_DrillSelectionDialog> {
  late PlayerSide _side = widget.selection.side;
  late int _elo = widget.selection.elo;
  late int? _target = widget.selection.targetMoves;
  late int _count = widget.selection.positionCount;

  bool get _endgame => widget.selection.kind == DrillKind.endgame;

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: Text(drillTitle(context, widget.selection, null)),
    content: SizedBox(
      width: 400,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!_endgame) ...[
            DrillSideSelector(
              value: _side,
              onChanged: (side) => setState(() => _side = side),
            ),
            const SizedBox(height: 12),
          ],
          DrillRatingSlider(
            value: _elo,
            onChanged: (elo) => setState(() => _elo = elo),
          ),
          DrillTargetSlider(
            value: _target,
            onChanged: (target) => setState(() => _target = target),
          ),
          if (_endgame) ...[
            Text(
              l10n(context).drillPositionsValue(displayNumber(context, _count)),
            ),
            Slider(
              min: 1,
              max: drillMaximumEndgamePositions.toDouble(),
              divisions: drillMaximumEndgamePositions - 1,
              value: _count.toDouble(),
              label: displayNumber(context, _count),
              onChanged: (value) => setState(() => _count = value.round()),
            ),
          ],
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(l10n(context).cancel),
      ),
      FilledButton(
        key: const ValueKey('drill-selection-save'),
        onPressed: () => Navigator.pop(
          context,
          widget.selection.copyWith(
            side: _side,
            elo: _elo,
            targetMoves: () => _target,
            positionCount: _count,
          ),
        ),
        child: Text(l10n(context).done),
      ),
    ],
  );
}

class _PresetNameDialog extends StatefulWidget {
  @override
  State<_PresetNameDialog> createState() => _PresetNameDialogState();
}

class _PresetNameDialogState extends State<_PresetNameDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(l10n(context).drillSavePreset),
    content: TextField(
      key: const ValueKey('drill-preset-name'),
      controller: _controller,
      autofocus: true,
      maxLength: 60,
      decoration: InputDecoration(labelText: l10n(context).drillPresetName),
      onSubmitted: (value) => Navigator.pop(context, value),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: Text(l10n(context).cancel),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context, _controller.text),
        child: Text(l10n(context).drillSave),
      ),
    ],
  );
}

class DrillHistoryPage extends StatefulWidget {
  const DrillHistoryPage({super.key});

  @override
  State<DrillHistoryPage> createState() => _DrillHistoryPageState();
}

class _DrillHistoryPageState extends State<DrillHistoryPage> {
  List<DrillHistoryEntry>? _entries;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    try {
      final entries = await DrillStore.readHistory();
      if (mounted) setState(() => _entries = entries);
    } catch (error, stackTrace) {
      unawaited(AppDiagnostics.record('drill-history', error, stackTrace));
      if (mounted) setState(() => _entries = const []);
    }
  }

  Future<void> _clear() async {
    try {
      await DrillStore.clearHistory();
    } catch (error, stackTrace) {
      unawaited(AppDiagnostics.record('drill-history-clear', error, stackTrace));
    }
    if (mounted) setState(() => _entries = const []);
  }

  @override
  Widget build(BuildContext context) {
    final entries = _entries;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n(context).drillHistory),
        actions: [
          if (entries?.isNotEmpty == true)
            IconButton(
              tooltip: l10n(context).drillClearHistory,
              onPressed: _clear,
              icon: const Icon(Icons.delete_sweep_outlined),
            ),
        ],
      ),
      body: SafeArea(
        child: entries == null
            ? const Center(child: CircularProgressIndicator())
            : entries.isEmpty
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    l10n(context).drillHistoryEmpty,
                    textAlign: TextAlign.center,
                  ),
                ),
              )
            : ListView.separated(
                itemCount: entries.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (context, index) {
                  final entry = entries[index];
                  final local = entry.completedAt.toLocal();
                  final date =
                      '${local.year}/${local.month.toString().padLeft(2, '0')}/${local.day.toString().padLeft(2, '0')}';
                  return ListTile(
                    title: Text(entry.title),
                    subtitle: Text(
                      [
                        date,
                        'Maia ${displayNumber(context, entry.elo)}',
                        l10n(context).drillMovesCompact(
                          displayNumber(context, entry.playerMoves),
                        ),
                        if (entry.accuracy != null)
                          '${l10n(context).accuracy}: ${displayNumber(context, entry.accuracy!, decimalDigits: 1)}%',
                        if (entry.estimatedRating != null)
                          l10n(context).drillEstimatedRatingShort(
                            displayNumber(context, entry.estimatedRating!),
                          ),
                      ].join(' · '),
                    ),
                  );
                },
              ),
      ),
    );
  }
}
