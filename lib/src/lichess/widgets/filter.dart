// Adapted from Lichess Mobile 08d3fda1828bc35ac4c0544214505d30ae16b3bb.
// GPL-3.0; source and adaptations: ../UPSTREAM.md.
//
// widgets/filter.dart, with PlatformChoiceChip's Android chips (ChoiceChip or
// FilterChip) in place of PlatformChoiceChip (Android only).
import 'package:flutter/material.dart';

enum FilterType {
  /// Only one choice is intended to be selected at a time ([ChoiceChip]).
  singleChoice,

  /// Multiple choices can be selected at the same time ([FilterChip]).
  multipleChoice,
}

/// Displays a group of choices that can be selected or deselected, under an
/// optional title.
class Filter<T> extends StatelessWidget {
  const Filter({
    this.filterName,
    required this.filterType,
    required this.choices,
    this.showCheckmark = true,
    required this.choiceSelected,
    required this.choiceLabel,
    required this.onSelected,
    super.key,
  });

  /// Will be displayed above the choices as a title.
  final String? filterName;

  /// Controls how choices in a [Filter] are displayed.
  final FilterType filterType;

  /// The choices that will be displayed.
  final Iterable<T> choices;

  /// Whether to show a checkmark next to selected choices.
  final bool showCheckmark;

  /// Called to determine whether a choice is currently selected.
  final bool Function(T choice) choiceSelected;

  /// Determines label to display for the given choice.
  final Widget Function(T choice) choiceLabel;

  /// Called when a choice is selected or deselected.
  final void Function(T value, bool selected) onSelected;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (filterName != null) FilterTitle(filterName!),
        SizedBox(
          width: double.infinity,
          child: Wrap(
            spacing: 8.0,
            children: choices
                .map(
                  (choice) => filterType == FilterType.multipleChoice
                      ? FilterChip(
                          label: choiceLabel(choice),
                          selected: choiceSelected(choice),
                          onSelected: (value) => onSelected(choice, value),
                          showCheckmark: showCheckmark,
                        )
                      : ChoiceChip(
                          label: choiceLabel(choice),
                          selected: choiceSelected(choice),
                          onSelected: (value) => onSelected(choice, value),
                          showCheckmark: showCheckmark,
                        ),
                )
                .toList(growable: false),
          ),
        ),
      ],
    );
  }
}

/// The title of a group of chips (see [Filter]).
class FilterTitle extends StatelessWidget {
  const FilterTitle(this.title, {super.key});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10.0),
      child: Text(title, style: const TextStyle(fontSize: 18)),
    );
  }
}

/// A modal bottom sheet container that adapts to the content size
/// (widgets/adaptive_bottom_sheet.dart).
class BottomSheetScrollableContainer extends StatelessWidget {
  const BottomSheetScrollableContainer({
    required this.children,
    this.padding = const EdgeInsets.symmetric(vertical: 16.0),
    super.key,
  });

  final List<Widget> children;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    // The safe area is in the scroll view's padding, so that the content
    // scrolls under it.
    return SingleChildScrollView(
      padding: (padding ?? EdgeInsets.zero).add(MediaQuery.paddingOf(context)),
      child: ListBody(children: children),
    );
  }
}
