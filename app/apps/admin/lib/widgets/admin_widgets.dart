import 'dart:async';

import 'package:dm_core/dm_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Infinite list over a paged endpoint (`{ items, page, pageSize, totalCount }`): first page on open, next page
/// near the end, pull to refresh, and the shared loading / empty / error states (UX §6). Give it a new [key] when
/// its filters change so it starts again from page 1.
class PagedListView<T> extends StatefulWidget {
  const PagedListView({
    super.key,
    required this.fetch,
    required this.itemBuilder,
    required this.empty,
    this.header,
    this.padding = const EdgeInsets.fromLTRB(DmSize.gutter, 4, DmSize.gutter, 24),
    this.separator = 8,
  });

  final Future<PagedResult<T>> Function(int page) fetch;
  final Widget Function(BuildContext context, T item) itemBuilder;
  final Widget empty;

  /// Shown above the items (e.g. totals); scrolls with the list.
  final Widget? header;
  final EdgeInsets padding;
  final double separator;

  @override
  State<PagedListView<T>> createState() => PagedListViewState<T>();
}

class PagedListViewState<T> extends State<PagedListView<T>> {
  final List<T> _items = [];
  int _page = 0;
  bool _hasMore = true;
  bool _loading = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    unawaited(_loadMore());
  }

  /// Starts again from page 1 (after an edit, or pull to refresh).
  Future<void> reload() async {
    setState(() {
      _items.clear();
      _page = 0;
      _hasMore = true;
      _error = null;
    });
    await _loadMore();
  }

  Future<void> _loadMore() async {
    if (_loading || !_hasMore) {
      return;
    }
    setState(() => _loading = true);
    try {
      final result = await widget.fetch(_page + 1);
      if (!mounted) {
        return;
      }
      setState(() {
        _items.addAll(result.items);
        _page = result.page;
        _hasMore = result.hasMore;
        _error = null;
      });
    } on Object catch (error, stackTrace) {
      ErrorReporting.reportCaught(error, stackTrace, action: 'load next page');
      if (mounted) {
        setState(() => _error = error);
      }
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_items.isEmpty) {
      final Widget body;
      if (_error != null) {
        body = ErrorView(error: _error!, onRetry: reload);
      } else if (_loading || _hasMore) {
        body = const SkeletonList();
      } else {
        body = widget.empty;
      }
      return RefreshIndicator(
        onRefresh: reload,
        child: ListView(
          padding: widget.padding,
          children: [?widget.header, body],
        ),
      );
    }
    final headerCount = widget.header == null ? 0 : 1;
    final footerCount = (_hasMore || _error != null) ? 1 : 0;
    return RefreshIndicator(
      onRefresh: reload,
      child: NotificationListener<ScrollNotification>(
        onNotification: (notification) {
          if (notification.metrics.extentAfter < 600) {
            unawaited(_loadMore());
          }
          return false;
        },
        child: ListView.separated(
          padding: widget.padding,
          itemCount: headerCount + _items.length + footerCount,
          separatorBuilder: (_, _) => SizedBox(height: widget.separator),
          itemBuilder: (context, index) {
            if (index < headerCount) {
              return widget.header!;
            }
            final i = index - headerCount;
            if (i < _items.length) {
              return widget.itemBuilder(context, _items[i]);
            }
            if (_error != null) {
              return ErrorView(error: _error!, onRetry: _loadMore, compact: true);
            }
            return const Padding(
              padding: EdgeInsets.all(16),
              child: Center(child: CircularProgressIndicator()),
            );
          },
        ),
      ),
    );
  }
}

/// Search box that reports the text after the user pauses typing.
class SearchField extends StatefulWidget {
  const SearchField({super.key, required this.hint, required this.onChanged, this.initial = ''});

  final String hint;
  final String initial;
  final ValueChanged<String> onChanged;

  @override
  State<SearchField> createState() => _SearchFieldState();
}

class _SearchFieldState extends State<SearchField> {
  late final TextEditingController _controller = TextEditingController(text: widget.initial);
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _changed(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () => widget.onChanged(value.trim()));
    setState(() {});
  }

  @override
  Widget build(BuildContext context) => TextField(
    controller: _controller,
    onChanged: _changed,
    textInputAction: TextInputAction.search,
    decoration: InputDecoration(
      hintText: widget.hint,
      prefixIcon: const Icon(Icons.search_rounded),
      suffixIcon: _controller.text.isEmpty
          ? null
          : IconButton(
              tooltip: 'Clear',
              icon: const Icon(Icons.close_rounded),
              onPressed: () {
                _controller.clear();
                _changed('');
              },
            ),
    ),
  );
}

/// One-line row of filter chips (single choice); `null` value = "All".
class ChoiceChips<T> extends StatelessWidget {
  const ChoiceChips({super.key, required this.options, required this.selected, required this.onSelected});

  final Map<T?, String> options;
  final T? selected;
  final ValueChanged<T?> onSelected;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: Row(
      children: [
        for (final option in options.entries) ...[
          ChoiceChip(
            label: Text(option.value),
            selected: option.key == selected,
            showCheckmark: false,
            onSelected: (_) => onSelected(option.key),
          ),
          const SizedBox(width: 8),
        ],
      ],
    ),
  );
}

/// Big number with a label, for the dashboard and report totals.
class KpiTile extends StatelessWidget {
  const KpiTile({super.key, required this.label, required this.value, required this.icon, this.tone = Tone.ok, this.onTap});

  final String label;
  final String value;
  final IconData icon;
  final Tone tone;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => AppCard(
    onTap: onTap,
    padding: const EdgeInsets.all(14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        IconTile(icon, tone: tone, size: 36),
        const SizedBox(height: 10),
        Text(value, style: dmStyle(24, FontWeight.w800, color: context.dm.text, tabular: true)),
        Text(label, style: context.text.bodySmall, maxLines: 2),
      ],
    ),
  );
}

/// Simple vertical bar chart (no chart package): one bar per value, labels under every [labelEvery]th bar.
class BarChart extends StatelessWidget {
  const BarChart({super.key, required this.values, required this.labels, this.height = 140, this.labelEvery = 3});

  final List<int> values;
  final List<String> labels;
  final double height;
  final int labelEvery;

  @override
  Widget build(BuildContext context) {
    final c = context.dm;
    final max = values.fold<int>(0, (a, b) => a > b ? a : b);
    return Semantics(
      label: 'Bar chart: ${[for (var i = 0; i < values.length; i++) if (values[i] > 0) '${labels[i]} ${values[i]}'].join(', ')}',
      child: SizedBox(
        height: height + 20,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (var i = 0; i < values.length; i++)
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Tooltip(
                      message: '${labels[i]}: ${values[i]}',
                      child: Container(
                        margin: const EdgeInsets.symmetric(horizontal: 1.5),
                        height: max == 0 ? 2 : (values[i] / max * height).clamp(2, height),
                        decoration: BoxDecoration(
                          color: values[i] == 0 ? c.sunken : c.primary,
                          borderRadius: const BorderRadius.vertical(top: Radius.circular(3)),
                        ),
                      ),
                    ),
                    SizedBox(
                      height: 20,
                      child: i % labelEvery == 0
                          ? FittedBox(child: Text(labels[i], style: context.text.labelSmall))
                          : null,
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// GST date range (both days inclusive), picked with the platform date range picker.
/// Occupancy of every vehicle type at a lot: "Type 3/4" where the lot sets a capacity for it, "Type 3" where it
/// doesn't ("Category · Type" when two categories share a type name). Full types are amber, types over capacity red.
class TypeOccupancyBadges extends StatelessWidget {
  const TypeOccupancyBadges(this.byType, {super.key});

  final List<LotTypeOccupancy> byType;

  @override
  Widget build(BuildContext context) {
    final names = <String, int>{};
    for (final t in byType) {
      names[t.type] = (names[t.type] ?? 0) + 1;
    }
    String label(LotTypeOccupancy t) => names[t.type]! > 1 ? '${t.category} · ${t.type}' : t.type;
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final t in byType)
          StatusBadge(
            t.capacity == null ? '${label(t)} ${t.occupied}' : '${label(t)} ${t.occupied}/${t.capacity}',
            tone: switch (t.available) {
              final a? when a < 0 => Tone.bad,
              0 => Tone.warn,
              _ => Tone.neutral,
            },
          ),
      ],
    );
  }
}

class DateRange {
  const DateRange(this.from, this.to);

  /// The last [days] days up to today (GST).
  factory DateRange.lastDays(int days) {
    final today = Gst.today();
    return DateRange(today.subtract(Duration(days: days - 1)), today);
  }

  factory DateRange.thisMonth() {
    final today = Gst.today();
    return DateRange(DateTime(today.year, today.month), today);
  }

  final DateTime from;
  final DateTime to;

  String get label {
    String d(DateTime x) => '${x.day} ${const ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'][x.month - 1]}';
    return from == to ? '${d(from)} ${from.year}' : '${d(from)} – ${d(to)} ${to.year}';
  }

  @override
  bool operator ==(Object other) => other is DateRange && other.from == from && other.to == to;

  @override
  int get hashCode => Object.hash(from, to);
}

/// Button showing a date range; tapping opens the picker (max [maxDays] days, the reports' limit).
class DateRangeButton extends StatelessWidget {
  const DateRangeButton({super.key, required this.range, required this.onChanged, this.maxDays = 366});

  final DateRange range;
  final ValueChanged<DateRange> onChanged;
  final int maxDays;

  Future<void> _pick(BuildContext context) async {
    final today = Gst.today();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(today.year - 5),
      lastDate: today,
      initialDateRange: DateTimeRange(start: range.from, end: range.to),
      helpText: 'Pick dates (UAE time)',
    );
    if (picked == null) {
      return;
    }
    final days = picked.end.difference(picked.start).inDays + 1;
    if (days > maxDays && context.mounted) {
      showMessage(context, 'Pick at most $maxDays days.');
      return;
    }
    onChanged(DateRange(picked.start, picked.end));
  }

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
    // The theme makes buttons full width; this one sits in rows next to titles and filters.
    style: OutlinedButton.styleFrom(minimumSize: const Size(0, 44), padding: const EdgeInsets.symmetric(horizontal: 14)),
    onPressed: () => _pick(context),
    icon: const Icon(Icons.date_range_rounded),
    label: Text(range.label),
  );
}

/// Shows why a save failed. A stale record (409 CONCURRENCY_CONFLICT) gets a clear "reload" message; field
/// errors stay under their inputs; anything else is a snack bar with the server's reference.
void showSaveError(BuildContext context, ApiException error, {VoidCallback? onReload}) {
  if (error.isConflict) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Changed by someone else'),
        content: const Text('Someone saved this record after you opened it. Reload it to see their changes, then try again.'),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(dialogContext).pop();
              onReload?.call();
            },
            child: const Text('Reload'),
          ),
        ],
      ),
    );
    return;
  }
  if (error.fieldErrors.isEmpty) {
    showError(context, error);
  }
}

/// Text field section with a title, for long forms.
class FormSection extends StatelessWidget {
  const FormSection({super.key, required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SectionLabel(title),
      AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, child) in children.indexed) ...[if (i > 0) const SizedBox(height: 14), child],
          ],
        ),
      ),
    ],
  );
}

/// Photo in an add or edit form (D-068): shows the photo just chosen, else the saved one ([photoUrl]), else a
/// person icon. Nothing uploads until the form is saved ([savePhotoChoice]); [choice] null means unchanged.
class FormPhoto extends StatelessWidget {
  const FormPhoto({super.key, required this.photoUrl, required this.choice, required this.onChanged});

  final String? photoUrl;
  final PhotoChoice? choice;
  final ValueChanged<PhotoChoice> onChanged;

  bool get _hasPhoto => choice == null ? photoUrl != null : !choice!.isRemove;

  Future<void> _pick(BuildContext context) async {
    final picked = await pickPhoto(context, canRemove: _hasPhoto);
    if (picked != null) {
      onChanged(picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.dm;
    const size = 104.0;
    final image = switch (choice) {
      PhotoChoice(:final bytes?) => Image.memory(
        Uint8List.fromList(bytes),
        width: size,
        height: size,
        fit: BoxFit.cover,
      ),
      null when photoUrl != null => AuthImage(photoUrl!, width: size, height: size),
      _ => ColoredBox(
        color: c.surface2,
        child: Icon(Icons.person_rounded, size: 52, color: c.text3),
      ),
    };
    return Column(
      children: [
        Semantics(
          button: true,
          label: _hasPhoto ? 'Change photo' : 'Add photo',
          child: GestureDetector(
            onTap: () => _pick(context),
            child: Stack(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(DmSize.rCard),
                  child: SizedBox(width: size, height: size, child: image),
                ),
                Positioned(
                  right: 6,
                  bottom: 6,
                  child: DecoratedBox(
                    decoration: BoxDecoration(color: c.primary, shape: BoxShape.circle),
                    child: Padding(
                      padding: const EdgeInsets.all(7),
                      child: Icon(Icons.photo_camera_rounded, size: 18, color: c.onPrimary),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        TextButton(onPressed: () => _pick(context), child: Text(_hasPhoto ? 'Change photo' : 'Add photo (optional)')),
      ],
    );
  }
}

/// Saves the photo chosen in a form once the account itself is saved. The account is saved either way, so a failed
/// photo is not a failed save: returns a message for the person instead (null when all went well).
Future<String?> savePhotoChoice(
  PhotoChoice? choice, {
  required bool hadPhoto,
  required Future<void> Function(List<int> jpegBytes) upload,
  required Future<void> Function() remove,
}) async {
  try {
    if (choice == null) {
      return null;
    }
    if (choice.isRemove) {
      if (hadPhoto) {
        await remove();
      }
    } else {
      await upload(choice.bytes!);
    }
    return null;
  } on ApiException catch (error) {
    return 'The photo wasn’t saved: ${error.detail} Try again from the profile page.';
  }
}

/// How full the lots are (D-070): the overall figure across [lots] on top, then one bar per lot, fullest first as
/// given. Shows at most [maxRows] lots; [onSeeAll] then offers the rest. [onTap] opens a lot. Colours follow
/// [fillColor]; a lot over capacity shows a full red bar and how many it is over.
class LotFillChart extends StatelessWidget {
  const LotFillChart({super.key, required this.lots, this.maxRows, this.onTap, this.onSeeAll});

  final List<LotFill> lots;
  final int? maxRows;
  final ValueChanged<LotFill>? onTap;
  final VoidCallback? onSeeAll;

  @override
  Widget build(BuildContext context) {
    final shown = maxRows == null ? lots : lots.take(maxRows!).toList();
    final hidden = lots.length - shown.length;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LotFillSummary(lots: lots),
          for (final lot in shown) ...[const Divider(height: 22), _LotFillRow(lot: lot, onTap: onTap)],
          if (hidden > 0 && onSeeAll != null) ...[
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(onPressed: onSeeAll, child: Text('See all ${lots.length} lots')),
            ),
          ],
        ],
      ),
    );
  }
}

/// Overall fill across [lots] that have spaces set: "72%" and "540 / 750 spaces occupied", with one bar.
class LotFillSummary extends StatelessWidget {
  const LotFillSummary({super.key, required this.lots});

  final List<LotFill> lots;

  @override
  Widget build(BuildContext context) {
    final c = context.dm;
    final counted = lots.where((l) => l.capacity > 0);
    final occupied = counted.fold(0, (sum, l) => sum + l.occupied);
    final capacity = counted.fold(0, (sum, l) => sum + l.capacity);
    if (capacity == 0) {
      return Text('No lot has spaces set yet.', style: context.text.bodyMedium);
    }
    final ratio = occupied / capacity;
    final color = fillColor(c, ratio);
    return Semantics(
      label: 'All lots: ${fillPercent(ratio)} full, $occupied of $capacity spaces occupied',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(fillPercent(ratio), style: dmStyle(32, FontWeight.w800, color: color, tabular: true, spacing: -.5)),
              const SizedBox(width: 10),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 5),
                  child: Text('full · $occupied / $capacity spaces occupied', style: context.text.bodyMedium),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          _FillBar(ratio: ratio, color: color, height: 12),
        ],
      ),
    );
  }
}

class _LotFillRow extends StatelessWidget {
  const _LotFillRow({required this.lot, this.onTap});

  final LotFill lot;
  final ValueChanged<LotFill>? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.dm;
    final ratio = lot.ratio;
    final color = ratio == null ? c.text3 : fillColor(c, ratio);
    final over = lot.occupied - lot.capacity;
    return Semantics(
      button: onTap != null,
      label: ratio == null
          ? '${lot.name}: ${lot.occupied} parked, no spaces set'
          : '${lot.name}: ${fillPercent(ratio)} full, ${lot.occupied} of ${lot.capacity} spaces'
                '${lot.isOverCapacity ? ', $over over capacity' : ''}',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap == null ? null : () => onTap!(lot),
        borderRadius: BorderRadius.circular(8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(lot.name, style: context.text.titleSmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
                const SizedBox(width: 8),
                Text(
                  ratio == null ? '${lot.occupied} parked' : '${lot.occupied} / ${lot.capacity}',
                  style: dmStyle(13, FontWeight.w600, color: c.text2, tabular: true),
                ),
                SizedBox(
                  width: 56,
                  child: Text(
                    ratio == null ? '—' : fillPercent(ratio),
                    textAlign: TextAlign.end,
                    style: dmStyle(15, FontWeight.w800, color: color, tabular: true),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            if (ratio == null)
              Text('No spaces set for this lot', style: context.text.labelMedium)
            else
              _FillBar(ratio: ratio, color: color),
            if (lot.isOverCapacity) ...[
              const SizedBox(height: 4),
              Text('$over over capacity', style: dmStyle(12.5, FontWeight.w700, color: c.dText)),
            ],
          ],
        ),
      ),
    );
  }
}

class _FillBar extends StatelessWidget {
  const _FillBar({required this.ratio, required this.color, this.height = 8});

  final double ratio;
  final Color color;
  final double height;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(height / 2),
    child: LinearProgressIndicator(
      value: ratio.clamp(0, 1).toDouble(),
      minHeight: height,
      color: color,
      backgroundColor: context.dm.sunken,
    ),
  );
}

/// Whole-number input (capacities, counts, minutes).
class NumberField extends StatelessWidget {
  const NumberField({
    super.key,
    required this.controller,
    required this.label,
    this.errorText,
    this.helperText,
    this.min = 0,
    this.max = 100000,
  });

  final TextEditingController controller;
  final String label;
  final String? errorText;
  final String? helperText;
  final int min;
  final int max;

  @override
  Widget build(BuildContext context) => TextFormField(
    controller: controller,
    keyboardType: TextInputType.number,
    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
    decoration: InputDecoration(labelText: label, errorText: errorText, helperText: helperText, helperMaxLines: 3),
    validator: (value) {
      final number = int.tryParse(value ?? '');
      if (number == null) {
        return 'Enter a number.';
      }
      return number < min || number > max ? 'Use $min to $max.' : null;
    },
  );
}

/// Generic list row: leading icon or avatar, title, subtitle lines, trailing widget, chevron when tappable.
class ListRow extends StatelessWidget {
  const ListRow({super.key, required this.title, this.leading, this.subtitle, this.trailing, this.onTap, this.flat = false});

  final Widget? leading;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool flat;

  @override
  Widget build(BuildContext context) => AppCard(
    onTap: onTap,
    flat: flat,
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    child: Row(
      children: [
        if (leading != null) ...[leading!, const SizedBox(width: 12)],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: context.text.titleSmall, maxLines: 1, overflow: TextOverflow.ellipsis),
              if (subtitle != null) Text(subtitle!, style: context.text.bodySmall, maxLines: 2, overflow: TextOverflow.ellipsis),
            ],
          ),
        ),
        if (trailing != null) ...[const SizedBox(width: 8), trailing!],
        if (onTap != null) Icon(Icons.chevron_right_rounded, color: context.dm.text3),
      ],
    ),
  );
}

/// "Active" / "Inactive" badge for master data and accounts.
Widget activeBadge(bool isActive) => isActive
    ? const StatusBadge('Active', tone: Tone.ok, icon: Icons.check_circle_rounded)
    : const StatusBadge('Inactive', tone: Tone.neutral, icon: Icons.block_rounded);

/// Asks for one line of text (names of categories, types, areas, locations). Returns null when cancelled.
Future<String?> askText(
  BuildContext context, {
  required String title,
  required String label,
  String initial = '',
  String action = 'Save',
  String? message,
  String emptyMessage = 'Enter a name.',
  int minLength = 1,
  int? maxLength,
  bool multiline = false,
}) {
  final controller = TextEditingController(text: initial);
  final form = GlobalKey<FormState>();
  return showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Form(
        key: form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (message != null) ...[Text(message), const SizedBox(height: 12)],
            TextFormField(
              controller: controller,
              autofocus: true,
              maxLength: maxLength,
              minLines: multiline ? 2 : 1,
              maxLines: multiline ? 4 : 1,
              textCapitalization: multiline ? TextCapitalization.sentences : TextCapitalization.words,
              decoration: InputDecoration(labelText: label),
              validator: (value) => (value ?? '').trim().length < minLength ? emptyMessage : null,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel')),
        TextButton(
          onPressed: () {
            if (form.currentState!.validate()) {
              Navigator.of(context).pop(controller.text.trim());
            }
          },
          child: Text(action),
        ),
      ],
    ),
  ).whenComplete(controller.dispose);
}

/// Copies [text] and confirms with a snack bar.
Future<void> copyText(BuildContext context, String text, {String what = 'Copied'}) async {
  await Clipboard.setData(ClipboardData(text: text));
  if (context.mounted) {
    showMessage(context, '$what.');
  }
}

/// Field label for a VehicleStatus the admin can set.
String vehicleStatusLabel(VehicleStatus status) => switch (status) {
  VehicleStatus.available => 'Available',
  VehicleStatus.active => 'On the road',
  VehicleStatus.inactive => 'Inactive',
  VehicleStatus.underMaintenance => 'Under maintenance',
};

/// FutureBuilder that only starts a new request when [requestKey] changes (filters), not on every rebuild.
/// [retry] restarts the same request.
class KeyedFutureBuilder<T> extends StatefulWidget {
  const KeyedFutureBuilder({super.key, required this.requestKey, required this.load, required this.builder});

  final Object requestKey;
  final Future<T> Function() load;
  final Widget Function(BuildContext context, AsyncSnapshot<T> snapshot, VoidCallback retry) builder;

  @override
  State<KeyedFutureBuilder<T>> createState() => _KeyedFutureBuilderState<T>();
}

class _KeyedFutureBuilderState<T> extends State<KeyedFutureBuilder<T>> {
  late Future<T> _future = widget.load();

  @override
  void didUpdateWidget(KeyedFutureBuilder<T> old) {
    super.didUpdateWidget(old);
    if (old.requestKey != widget.requestKey) {
      _future = widget.load();
    }
  }

  void _retry() => setState(() => _future = widget.load());

  @override
  Widget build(BuildContext context) =>
      FutureBuilder<T>(future: _future, builder: (context, snapshot) => widget.builder(context, snapshot, _retry));
}
