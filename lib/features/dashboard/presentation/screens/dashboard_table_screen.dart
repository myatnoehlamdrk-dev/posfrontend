import 'package:flutter/material.dart';
import 'package:posfrontend/shared/l10n/l10n_x.dart';
import 'package:posfrontend/features/dashboard/data/repositories/dashboard_repository_impl.dart';
import 'package:posfrontend/features/dashboard/domain/entities/dashboard_table.dart';
import 'package:posfrontend/features/dashboard/domain/entities/dashboard_tables.dart';
import 'package:posfrontend/features/dashboard/presentation/services/dashboard_table_export.dart';
import 'package:posfrontend/features/dashboard/presentation/viewmodels/dashboard_table_view_model.dart';
import 'package:posfrontend/features/dashboard/presentation/widgets/dashboard_table_skeleton.dart';
import 'package:posfrontend/features/dashboard/presentation/widgets/product_row_thumb.dart';
import 'package:posfrontend/shared/services/report_download.dart';
import 'package:posfrontend/shared/theme/app_palette.dart';
import 'package:posfrontend/shared/theme/app_typography.dart';
import 'package:posfrontend/shared/theme/palette_x.dart';
import 'package:posfrontend/shared/widgets/app_page_transitions.dart';
import 'package:posfrontend/shared/widgets/app_screen_top_bar.dart';
import 'package:posfrontend/shared/widgets/error_retry_view.dart';
import 'package:posfrontend/shared/widgets/price_text.dart';
import 'package:posfrontend/shared/widgets/snackbar_helper.dart';

/// A read-only table of dashboard rows.
///
/// One screen serves all six tables because the only things that differ are the
/// endpoint and the column list, and both arrive as data in [spec]. Building a
/// sixth bespoke screen would be six copies of the same paging, month filter,
/// and empty-state logic to keep in step.
///
/// Rows load lazily: the first page comes from the API and the next page is
/// fetched when the user scrolls near the bottom. Row numbers keep counting
/// across pages so the number a row carries is its position in the whole result
/// set, not in the currently loaded slice.
///
/// The header and the rows share one horizontal [ScrollController]. That is the
/// whole trick to making this look like a table: a table whose header scrolls
/// independently of its body is not a table, and the usual alternative, two
/// separate horizontal lists, only stays aligned if both are told about each
/// other's offset.
class DashboardTableScreen extends StatefulWidget {
  final DashboardTableSpec spec;

  /// Extra query parameters merged into every request, such as `low: 1`.
  final Map<String, dynamic> query;

  /// Adds a Most / Least segmented control above the table. Only the
  /// most/least-bought table uses it; the other five have nothing to toggle.
  final bool showDirectionToggle;

  /// Which side of the toggle the screen opens on. The most-bought and
  /// least-bought cards share one endpoint, so the card that was tapped decides
  /// which one you land on, rather than both opening on Most.
  final String initialDirection;

  /// Drops the scaffold and top bar so the table can live inside a tab of
  /// another screen (the sales reports screen). The toolbar and body are
  /// unchanged.
  final bool embedded;

  const DashboardTableScreen({
    super.key,
    required this.spec,
    this.query = const {},
    this.showDirectionToggle = false,
    this.initialDirection = 'desc',
    this.embedded = false,
  });

  static Route<void> route({
    required DashboardTableSpec spec,
    Map<String, dynamic> query = const {},
    bool showDirectionToggle = false,
    String initialDirection = 'desc',
  }) {
    return AppPageTransitions.fadeSlide<void>(
      DashboardTableScreen(
        spec: spec,
        query: query,
        showDirectionToggle: showDirectionToggle,
        initialDirection: initialDirection,
      ),
    );
  }

  @override
  State<DashboardTableScreen> createState() => _DashboardTableScreenState();
}

class _DashboardTableScreenState extends State<DashboardTableScreen> {
  static const double _numberWidth = 48;

  /// The row-number column, used by every table except the ones that opt into
  /// a product photo through [DashboardTableSpec.showThumbnail].
  ///
  /// The value it shows is the row's position in the already-loaded list
  /// (`index + 1`), so numbering starts at 1 and keeps counting as more pages
  /// arrive without any already visible row changing its number.
  static const TableColumn _numberColumn = TableColumn(
    label: '#',
    width: _numberWidth,
    align: TableColumnAlign.right,
    kind: TableValueKind.number,
  );

  late final DashboardTableViewModel _viewModel;
  final ScrollController _vertical = ScrollController();
  final ScrollController _horizontal = ScrollController();

  /// True while a PDF/Excel export is being fetched and built, so the toolbar
  /// can show a spinner instead of letting a second tap start another export.
  bool _isExporting = false;

  @override
  void initState() {
    super.initState();
    // Only the sales table filters by date, and it opens on the current month
    // to today rather than on all time.
    final now = DateTime.now();
    final dateFiltering = widget.spec.showDateRangeFilter;
    _viewModel = DashboardTableViewModel(
      repository: DashboardRepositoryImpl(),
      endpoint: widget.spec.endpoint,
      fixedQuery: widget.query,
      direction: widget.showDirectionToggle ? widget.initialDirection : null,
      startDate: dateFiltering ? DateTime(now.year, now.month, 1) : null,
      endDate: dateFiltering ? now : null,
    )..load();
    _vertical.addListener(_onVerticalScroll);
  }

  void _onVerticalScroll() {
    if (!_vertical.hasClients) return;
    final position = _vertical.position;
    if (position.pixels >= position.maxScrollExtent - 240) {
      _viewModel.loadMore();
    }
  }

  @override
  void dispose() {
    _vertical.removeListener(_onVerticalScroll);
    _vertical.dispose();
    _horizontal.dispose();
    _viewModel.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;

    final content = ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) {
        return Column(
          children: [
            _buildToolbar(p),
            Expanded(child: _buildBody(p)),
          ],
        );
      },
    );

    if (widget.embedded) return content;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: Column(
          children: [
            AppScreenTopBar(
              title: context.l10n.t(widget.spec.title),
              showMenuButton: false,
              showBackButton: true,
            ),
            Expanded(child: content),
          ],
        ),
      ),
    );
  }

  Widget _buildToolbar(AppPalette p) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: BoxDecoration(
        color: p.surface,
        border: Border(bottom: BorderSide(color: p.border)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (widget.showDirectionToggle) ...[
            _DirectionToggle(
              value: _viewModel.direction ?? 'desc',
              onChanged: _viewModel.setDirection,
            ),
            const SizedBox(height: 10),
          ],
          if (widget.spec.showDateRangeFilter) ...[
            _DateRangeFilter(
              start: _viewModel.startDate,
              end: _viewModel.endDate,
              onChanged: _viewModel.setDateRange,
              palette: p,
            ),
            const SizedBox(height: 10),
          ],
          Row(
            children: [
              Text(
                context.l10n
                    .t(_viewModel.total == 1 ? '1 row' : '{v1} rows')
                    .replaceAll('{v1}', _viewModel.total.toString()),
                style: TextStyle(
                  fontSize: AppTypography.labelSmallSize,
                  fontWeight: FontWeight.w600,
                  color: p.textSecondary,
                ),
              ),
              if (_viewModel.total > _viewModel.rows.length) ...[
                Text(
                  context.l10n
                      .t('  ·  showing {v1}')
                      .replaceAll('{v1}', (_viewModel.rows.length).toString()),
                  style: TextStyle(
                    fontSize: AppTypography.labelSmallSize,
                    color: p.textMuted,
                  ),
                ),
              ],
              if (widget.spec.showExport) ...[
                const Spacer(),
                _buildExportButton(p),
              ],
            ],
          ),
          if (widget.spec.note != null) ...[
            const SizedBox(height: 4),
            Text(
              context.l10n.t(widget.spec.note!),
              style: TextStyle(
                fontSize: AppTypography.labelSmallSize,
                color: p.textMuted,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildExportButton(AppPalette p) {
    if (_isExporting) {
      return const SizedBox(
        width: 24,
        height: 24,
        child: Padding(
          padding: EdgeInsets.all(4),
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      );
    }

    return PopupMenuButton<ReportFormat>(
      tooltip: context.l10n.t('Download'),
      icon: Icon(Icons.download_outlined, size: 20, color: p.textSecondary),
      onSelected: _export,
      itemBuilder: (context) => [
        PopupMenuItem<ReportFormat>(
          value: ReportFormat.pdf,
          child: Row(
            children: [
              Icon(Icons.picture_as_pdf_outlined, size: 18, color: p.dangerFg),
              const SizedBox(width: 10),
              Text(context.l10n.t('PDF')),
            ],
          ),
        ),
        PopupMenuItem<ReportFormat>(
          value: ReportFormat.excel,
          child: Row(
            children: [
              Icon(Icons.table_chart_outlined, size: 18, color: p.successFg),
              const SizedBox(width: 10),
              Text(context.l10n.t('Excel')),
            ],
          ),
        ),
      ],
    );
  }

  /// Fetches every row for the current filters, builds the chosen file and
  /// hands it to [ReportDownload]. The full table is exported, not just the
  /// pages that happen to be on screen.
  Future<void> _export(ReportFormat format) async {
    if (_isExporting) return;

    setState(() => _isExporting = true);
    try {
      final rows = await _viewModel.fetchAllRows();
      if (!mounted) return;

      if (rows.isEmpty) {
        showErrorMessage(
          context,
          context.l10n.t('There is nothing to export.'),
        );
        return;
      }

      final headers = [
        for (final column in widget.spec.columns) context.l10n.t(column.label),
      ];

      final bytes = await DashboardTableExport.build(
        format: format,
        spec: widget.spec,
        headers: headers,
        rows: rows,
        title: context.l10n.t(widget.spec.title),
        periodLabel: _periodLabel(),
      );
      if (!mounted) return;

      final filename =
          '${_fileSlug(widget.spec.title)}_${_periodSlug()}.'
          '${format == ReportFormat.pdf ? 'pdf' : 'xlsx'}';
      final started = await ReportDownload.save(
        bytes,
        filename: filename,
        mimeType: format == ReportFormat.pdf
            ? 'application/pdf'
            : 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
      );
      if (!mounted) return;

      if (!started) {
        showErrorMessage(
          context,
          context.l10n.t('The download could not be started. Try again.'),
        );
        return;
      }

      showSuccessMessage(context, context.l10n.t('Report downloaded'));
    } catch (_) {
      if (!mounted) return;
      showErrorMessage(context, context.l10n.t('Failed to export the report.'));
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  String _periodLabel() {
    final start = _viewModel.startDate;
    final end = _viewModel.endDate;

    if (start == null && end == null) return context.l10n.t('All time');
    if (start != null && end != null) {
      return '${_day(start)} - ${_day(end)}';
    }
    if (start != null) return '${context.l10n.t('From')} ${_day(start)}';
    return '${context.l10n.t('Until')} ${_day(end!)}';
  }

  String _periodSlug() {
    final start = _viewModel.startDate;
    final end = _viewModel.endDate;

    if (start == null && end == null) return 'all_time';
    if (start != null && end != null) return '${_day(start)}_${_day(end)}';
    if (start != null) return 'from_${_day(start)}';
    return 'to_${_day(end!)}';
  }

  static String _day(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  static String _fileSlug(String title) {
    final slug = title
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_|_$'), '');
    return slug.isEmpty ? 'report' : slug;
  }

  Widget _buildBody(AppPalette p) {
    if (_viewModel.isLoading && !_viewModel.hasLoaded) {
      return DashboardTableSkeleton(
        columns: widget.spec.columns,
        totalWidth: _tableWidth,
        leadWidth: _leadColumn.width,
      );
    }

    if (_viewModel.hasError && _viewModel.rows.isEmpty) {
      return _Message(
        icon: Icons.cloud_off,
        title: context.l10n.t('Could not load'),
        detail: _viewModel.errorMessage ?? 'Something went wrong.',
        actionLabel: 'Retry',
        onAction: _viewModel.load,
      );
    }

    if (_viewModel.rows.isEmpty) {
      return _Message(
        icon: Icons.inbox,
        title: context.l10n.t('Nothing to show'),
        detail: 'There are no rows in this table yet.',
      );
    }

    return RefreshIndicator(
      onRefresh: _viewModel.refresh,
      color: p.accentText,
      backgroundColor: p.surface,
      child: ListView(
        controller: _vertical,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          _buildTable(p),
          if (_viewModel.isLoadingMore)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: Center(
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: p.accentText,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// The width the leading column adds on top of the spec's own width.
  double get _tableWidth => widget.spec.totalWidth + _leadColumn.width;

  /// The leading column is the row number, or a product photo on the stock
  /// tables, where the photo is what the user scans for.
  TableColumn get _leadColumn => widget.spec.showThumbnail
      ? const TableColumn(
          label: 'Photo',
          width: 64,
          align: TableColumnAlign.left,
        )
      : _numberColumn;

  Widget _buildTable(AppPalette p) {
    return Container(
      margin: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: p.border),
      ),
      clipBehavior: Clip.antiAlias,
      // One horizontal viewport for the header and every row. The rows are a
      // fixed-page slice of the already-fetched list, and new pages arrive at
      // the bottom, so building them together is simpler than keeping two
      // scroll views in step.
      child: SingleChildScrollView(
        controller: _horizontal,
        scrollDirection: Axis.horizontal,
        child: SizedBox(
          width: _tableWidth,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildHeaderRow(p),
              for (var i = 0; i < _viewModel.rows.length; i++) ...[
                if (i > 0) Divider(height: 1, color: p.border),
                _buildDataRow(p, _viewModel.rows[i], i),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeaderRow(AppPalette p) {
    return Container(
      color: p.surfaceAlt,
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          _cell(
            _leadColumn,
            widget.spec.showThumbnail
                ? Icon(Icons.photo_outlined, size: 14, color: p.textSecondary)
                : Text(
                    context.l10n.t(_leadColumn.label),
                    style: TextStyle(
                      fontSize: AppTypography.labelSmallSize,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.2,
                      color: p.textSecondary,
                    ),
                    textAlign: _textAlign(_leadColumn),
                  ),
          ),
          for (final column in widget.spec.columns)
            _cell(
              column,
              Text(
                context.l10n.t(column.label),
                style: TextStyle(
                  fontSize: AppTypography.labelSmallSize,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.2,
                  color: p.textSecondary,
                ),
                textAlign: _textAlign(column),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildDataRow(AppPalette p, DashboardTableRow row, int index) {
    // `index` walks the accumulated rows list, so 0 is the first row ever
    // loaded. Adding 1 gives a number that is stable across load-more: page 2
    // appends rows 16..30 without touching the 1..15 already on screen.
    final rowNumber = index + 1;

    return Container(
      color: index.isEven ? p.surface : p.surfaceAlt.withValues(alpha: 0.35),
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _cell(
            _leadColumn,
            widget.spec.showThumbnail
                ? ProductRowThumb(url: row.text('image'), size: 32)
                : Text(
                    rowNumber.toString(),
                    style: TextStyle(
                      fontSize: AppTypography.labelMediumSize,
                      color: p.textMuted,
                      fontWeight: FontWeight.w400,
                    ),
                    textAlign: _textAlign(_leadColumn),
                  ),
          ),
          for (final column in widget.spec.columns)
            _cell(
              column,
              // Money goes through PriceText, like every other money surface in
              // the app: it renders the full amount and scales down to the cell
              // instead of ellipsizing. An ellipsis here would cut the very
              // number the user clicked through to see — `MMK 1,234,5...` on a
              // sale worth millions.
              column.kind == TableValueKind.currency
                  ? PriceText(
                      row.number(column.fieldKey),
                      style: TextStyle(
                        fontSize: AppTypography.labelMediumSize,
                        fontWeight: FontWeight.w600,
                        color: p.textPrimary,
                      ),
                    )
                  : Text(
                      row.display(column),
                      style: TextStyle(
                        fontSize: AppTypography.labelMediumSize,
                        color: p.textPrimary,
                        fontWeight: column.kind == TableValueKind.text
                            ? FontWeight.w400
                            : FontWeight.w600,
                      ),
                      textAlign: _textAlign(column),
                      maxLines: column.wrap ? 3 : 1,
                      overflow: TextOverflow.ellipsis,
                    ),
            ),
        ],
      ),
    );
  }

  Widget _cell(TableColumn column, Widget child) {
    return SizedBox(
      width: column.width,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: Align(
          alignment: column.align == TableColumnAlign.right
              ? Alignment.centerRight
              : Alignment.centerLeft,
          child: child,
        ),
      ),
    );
  }

  TextAlign _textAlign(TableColumn column) =>
      column.align == TableColumnAlign.right ? TextAlign.right : TextAlign.left;
}

/// The sales table's calendar filter. The chip opens a day-range picker; a
/// reload happens only once the user applies a range, never while the picker is
/// open. Bounds are day precision; either side may be null ("all time").
class _DateRangeFilter extends StatelessWidget {
  final DateTime? start;
  final DateTime? end;
  final void Function(DateTime? start, DateTime? end) onChanged;
  final AppPalette palette;

  const _DateRangeFilter({
    required this.start,
    required this.end,
    required this.onChanged,
    required this.palette,
  });

  static const List<String> _monthShort = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  static String _fmt(DateTime d) =>
      '${d.day} ${_monthShort[d.month - 1]} ${d.year}';

  String get _label {
    if (start == null && end == null) return 'All time';
    if (start != null && end != null) return '${_fmt(start!)} – ${_fmt(end!)}';
    if (start != null) return 'From ${_fmt(start!)}';
    return 'Until ${_fmt(end!)}';
  }

  Future<void> _pick(BuildContext context) async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 5),
      lastDate: now,
      initialDateRange: (start != null && end != null)
          ? DateTimeRange(start: start!, end: end!)
          : null,
      helpText: context.l10n.t('Select date range'),
      saveText: context.l10n.t('Apply'),
    );
    if (picked == null) return;
    onChanged(picked.start, picked.end);
  }

  @override
  Widget build(BuildContext context) {
    final p = palette;
    final isAllTime = start == null && end == null;

    return Row(
      children: [
        Icon(Icons.date_range_outlined, size: 18, color: p.textMuted),
        const SizedBox(width: 8),
        Expanded(
          child: GestureDetector(
            onTap: () => _pick(context),
            child: Container(
              height: 38,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: p.surfaceAlt,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: p.border),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      context.l10n.t(_label),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: AppTypography.labelMediumSize,
                        fontWeight: FontWeight.w600,
                        color: p.textPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Icon(Icons.arrow_drop_down, size: 18, color: p.textMuted),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 4),
        IconButton(
          onPressed: isAllTime ? null : () => onChanged(null, null),
          icon: Icon(Icons.clear, size: 18, color: p.textMuted),
          tooltip: context.l10n.t('All time'),
        ),
      ],
    );
  }
}

class _DirectionToggle extends StatelessWidget {
  final String value;
  final ValueChanged<String> onChanged;

  const _DirectionToggle({required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    const options = {'desc': 'Most Bought', 'asc': 'Least Bought'};

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: p.surfaceAlt,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: p.border),
      ),
      child: Row(
        children: [
          for (final entry in options.entries)
            Expanded(
              child: GestureDetector(
                onTap: () => onChanged(entry.key),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  decoration: BoxDecoration(
                    color: value == entry.key ? p.primary : Colors.transparent,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    entry.value,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: AppTypography.labelMediumSize,
                      fontWeight: FontWeight.w600,
                      color: value == entry.key
                          ? Colors.white
                          : p.textSecondary,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Message extends StatelessWidget {
  final IconData icon;
  final String title;
  final String detail;
  final String? actionLabel;
  final VoidCallback? onAction;

  const _Message({
    required this.icon,
    required this.title,
    required this.detail,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return ErrorRetryView(
      icon: icon,
      title: title,
      message: detail,
      onRetry: onAction,
      retryLabel: actionLabel,
      accentColor: p.accentText,
      // Muted, not red: [_Message] also renders plain empty states, which
      // are not failures.
      messageColor: p.textMuted,
    );
  }
}
