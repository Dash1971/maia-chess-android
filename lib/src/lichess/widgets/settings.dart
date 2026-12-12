// Adapted from Lichess Mobile 08d3fda1828bc35ac4c0544214505d30ae16b3bb.
// GPL-3.0; source and adaptations: ../UPSTREAM.md.
//
// SettingsListTile, SwitchSettingTile and SliderSettingsTile
// (widgets/settings.dart), showChoicePicker
// (widgets/adaptive_choice_picker.dart) and the Material ListSection with its
// header (widgets/list.dart), Android only: no Cupertino branches, no loading
// skeleton, the subtitle shade from Styles.subtitleOpacity inlined, and the
// row's tap kept in its semantics. SwitchSettingTile names its switch for
// screen readers with the title's text. SliderSettingsTile adds a key, follows a
// value changed from outside (Reset settings), shows a value between steps at
// the nearest one, and is locked when onChangeEnd is null; the Material Switch
// and Slider stand in for the adaptive ones.
import 'package:flutter/material.dart';

import '../../../l10n/app_localizations.dart';

const kSettingsTileTitleMaxLines = 3;
const _subtitleOpacity = 0.7;
const _sectionTitle = TextStyle(fontSize: 18, fontWeight: FontWeight.bold);

/// A tappable list tile that represents a settings value.
class SettingsListTile extends StatelessWidget {
  const SettingsListTile({
    this.icon,
    required this.settingsLabel,
    required this.settingsValue,
    required this.onTap,
    this.explanation,
    this.trailing,
    this.enabled = true,
    super.key,
  });

  /// The icon of the settings value.
  final Widget? icon;

  /// The label of the settings value.
  final Text settingsLabel;
  final String settingsValue;
  final void Function()? onTap;

  /// The optional explanation of the settings.
  final String? explanation;

  /// Optional widget shown in the trailing slot instead of [settingsValue].
  final Widget? trailing;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      button: true,
      label: '${settingsLabel.data}: $settingsValue',
      enabled: enabled,
      // Upstream drops the tap action with the excluded ListTile; keep it so
      // Switch Access and Voice Access can open the picker.
      onTap: enabled ? onTap : null,
      excludeSemantics: true,
      child: ListTile(
        leading: icon,
        title: _SettingsTitle(title: settingsLabel),
        subtitle: explanation != null
            ? Text(
                explanation!,
                maxLines: 5,
                style: ListTileTheme.of(context).subtitleTextStyle
                    ?.copyWith(fontSize: TextTheme.of(context).bodySmall?.fontSize),
              )
            : null,
        enabled: enabled,
        onTap: onTap,
        trailing:
            trailing ??
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: MediaQuery.widthOf(context) * 0.25),
              child: Text(
                settingsValue,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.end,
                maxLines: kSettingsTileTitleMaxLines,
                style: TextStyle(
                  color: ColorScheme.of(context).onSurface.withValues(alpha: _subtitleOpacity),
                ),
              ),
            ),
      ),
    );
  }
}

class _SettingsTitle extends StatelessWidget {
  const _SettingsTitle({required this.title});
  final Text title;

  @override
  Widget build(BuildContext context) {
    return DefaultTextStyle.merge(
      maxLines: kSettingsTileTitleMaxLines,
      overflow: TextOverflow.ellipsis,
      child: Text.rich(TextSpan(children: [title.textSpan ?? TextSpan(text: title.data)])),
    );
  }
}

class SwitchSettingTile extends StatelessWidget {
  const SwitchSettingTile({
    required this.title,
    this.subtitle,
    required this.value,
    this.onChanged,
    this.leading,
    super.key,
  });
  final Text title;
  final Widget? subtitle;
  final bool value;
  final void Function(bool value)? onChanged;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: leading,
      title: _SettingsTitle(title: title),
      subtitle: subtitle != null
          ? DefaultTextStyle.merge(
              style: ListTileTheme.of(context).subtitleTextStyle
                  ?.copyWith(fontSize: TextTheme.of(context).bodySmall?.fontSize),
              child: subtitle!,
            )
          : null,
      trailing: Semantics(
        label: (title.data ?? title.textSpan?.toPlainText(includePlaceholders: false))?.trim(),
        child: Switch(
          value: value,
          onChanged: onChanged,
          padding: const EdgeInsets.only(left: 8.0),
        ),
      ),
    );
  }
}

class SliderSettingsTile extends StatefulWidget {
  const SliderSettingsTile({
    this.icon,
    this.title,
    required this.value,
    required this.values,
    this.explanation,
    required this.onChangeEnd,
    this.labelBuilder,
    super.key,
  });
  final Widget? icon;
  final Widget? title;
  final double value;
  final List<double> values;

  /// The optional explanation of the settings.
  final String? explanation;
  final void Function(double value)? onChangeEnd;
  final String Function(double)? labelBuilder;

  @override
  State<SliderSettingsTile> createState() => _SliderSettingsTileState();
}

class _SliderSettingsTileState extends State<SliderSettingsTile> {
  late int _index = _nearest(widget.value);

  int _nearest(double value) {
    var best = 0;
    for (var i = 1; i < widget.values.length; i++) {
      if ((widget.values[i] - value).abs() < (widget.values[best] - value).abs()) {
        best = i;
      }
    }
    return best;
  }

  @override
  void didUpdateWidget(SliderSettingsTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.value != oldWidget.value) {
      _index = _nearest(widget.value);
    }
  }

  @override
  Widget build(BuildContext context) {
    final slider = Slider(
      value: _index.toDouble(),
      min: 0,
      max: widget.values.length.toDouble() - 1,
      divisions: widget.values.length - 1,
      label: widget.labelBuilder?.call(widget.values[_index]) ?? widget.values[_index].toString(),
      onChanged: widget.onChangeEnd == null
          ? null
          : (value) {
              final newIndex = value.toInt();
              setState(() {
                _index = newIndex;
              });
            },
      onChangeEnd: (value) {
        widget.onChangeEnd?.call(widget.values[_index]);
      },
    );

    final subtitle = widget.explanation != null
        ? Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 4),
              Text(
                widget.explanation!,
                maxLines: 5,
                style: ListTileTheme.of(context).subtitleTextStyle
                    ?.copyWith(fontSize: TextTheme.of(context).bodySmall?.fontSize),
              ),
              if (widget.title != null) slider,
            ],
          )
        : widget.title != null
        ? slider
        : null;

    return ListTile(
      leading: widget.icon,
      title: widget.title ?? slider,
      subtitle: subtitle,
      trailing: widget.labelBuilder != null
          ? Text(widget.labelBuilder!.call(widget.values[_index]))
          : null,
    );
  }
}

/// Shows a dialog with radio buttons; picking one closes it.
Future<void> showChoicePicker<T>(
  BuildContext context, {
  Widget? title,
  required List<T> choices,
  required T selectedItem,
  required Widget Function(T choice) labelBuilder,
  void Function(T choice)? onSelectedItemChanged,
}) {
  final deviceHeight = MediaQuery.heightOf(context);
  return showDialog<void>(
    context: context,
    builder: (context) {
      final l10n = AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'));
      return AlertDialog(
        title: title,
        clipBehavior: Clip.hardEdge,
        contentPadding: const EdgeInsets.only(top: 16.0, bottom: 24.0),
        scrollable: true,
        content: Builder(
          builder: (context) {
            final List<Widget> choiceWidgets = choices
                .map((value) {
                  return RadioListTile<T>(title: labelBuilder(value), value: value);
                })
                .toList(growable: false);
            return RadioGroup(
              groupValue: selectedItem,
              onChanged: (value) {
                if (value is T && onSelectedItemChanged != null) {
                  onSelectedItemChanged(value);
                  Navigator.of(context).pop();
                }
              },
              child: choiceWidgets.length >= 10
                  ? SizedBox(
                      width: double.maxFinite,
                      height: deviceHeight * 0.6,
                      child: ListView(shrinkWrap: true, children: choiceWidgets),
                    )
                  : ListBody(children: choiceWidgets),
            );
          },
        ),
        actions: [
          TextButton(child: Text(l10n.cancel), onPressed: () => Navigator.of(context).pop()),
        ],
      );
    },
  );
}

/// A titled card of list rows.
class ListSection extends StatelessWidget {
  const ListSection({
    super.key,
    required this.children,
    this.header,
    this.headerTrailing,
    this.cardKey,
  });

  final List<Widget> children;

  /// Shown above the card. Typically a [Text] widget.
  final Widget? header;

  /// A widget to show at the end of the header.
  final Widget? headerTrailing;

  /// Key of the card, for tests that look inside one section.
  final Key? cardKey;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (header != null) ListSectionHeader(title: header!, trailing: headerTrailing),
          Card(
            key: cardKey,
            clipBehavior: Clip.hardEdge,
            margin: EdgeInsets.zero,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
          ),
        ],
      ),
    );
  }
}

class ListSectionHeader extends StatelessWidget {
  const ListSectionHeader({super.key, required this.title, this.trailing});

  final Widget title;

  /// A widget to show at the end of the header.
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            child: Semantics(
              headingLevel: 2,
              child: DefaultTextStyle.merge(style: _sectionTitle, child: title),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}
