part of '../main.dart';

/// A settings title led by its help button, for Lichess's SwitchSettingTile
/// and SliderSettingsTile, whose right side holds the switch or the value.
/// The button comes first so the tile's three-line title limit can never cut
/// it off (long titles at 200% text on a narrow phone).
Text settingsTitleWithHelp(
  BuildContext context,
  String title, {
  required VoidCallback onHelp,
  Key? helpKey,
  String? tooltip,
}) => Text.rich(
  TextSpan(
    children: [
      WidgetSpan(
        alignment: PlaceholderAlignment.middle,
        child: IconButton(
          key: helpKey,
          tooltip: tooltip ?? '${l10n(context).help} $title',
          onPressed: onHelp,
          icon: const Icon(Icons.info_outline),
        ),
      ),
      TextSpan(text: title),
    ],
  ),
);
