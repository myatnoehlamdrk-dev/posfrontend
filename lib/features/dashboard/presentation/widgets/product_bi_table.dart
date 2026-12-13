import 'package:flutter/material.dart';
import 'package:posfrontend/core/di/injection.dart';
import 'package:posfrontend/features/dashboard/data/repositories/dashboard_repository_impl.dart';
import 'package:posfrontend/features/dashboard/data/repositories/product_bi_repository_impl.dart';
import 'package:posfrontend/features/dashboard/domain/entities/dashboard_table.dart';
import 'package:posfrontend/features/dashboard/domain/entities/dashboard_tables.dart';
import 'package:posfrontend/features/dashboard/presentation/services/dashboard_table_export.dart';
import 'package:posfrontend/features/dashboard/presentation/services/product_bi_export.dart';
import 'package:posfrontend/features/dashboard/presentation/viewmodels/product_bi_view_model.dart';
import 'package:posfrontend/features/dashboard/presentation/widgets/bi_loading_more_row.dart';
import 'package:posfrontend/features/dashboard/presentation/widgets/bi_toolbar_icon_button.dart';
import 'package:posfrontend/features/product/data/datasources/product_remote_data_source.dart';
import 'package:posfrontend/features/product/domain/repositories/product_manage_repository.dart';
import 'package:posfrontend/features/product/domain/repositories/product_repository.dart';
import 'package:posfrontend/shared/l10n/l10n_x.dart';
import 'package:posfrontend/shared/services/report_download.dart';
import 'package:posfrontend/shared/theme/app_palette.dart';
import 'package:posfrontend/shared/theme/app_typography.dart';
import 'package:posfrontend/shared/theme/palette_x.dart';
import 'package:posfrontend/shared/widgets/snackbar_helper.dart';

/// The Product perspective of the Business Intelligence views.
///
/// This is deliberately a wide, grouped table rather than a card grid: the
/// point of the screen is to compare products across pricing, stock, customers,
/// logistics and performance at the same time. The columns are grouped into a
/// two-level header, and the header scrolls horizontally with the rows so the
/// labels stay above the values they describe.
///
/// Rows come from [ProductBiViewModel], which assembles them from the live
/// product and dashboard endpoints. Columns the POS does not collect stay
/// blank instead of showing a plausible-looking sample.
class ProductBiTable extends StatefulWidget {
  /// Optional injection point for tests and previews. Production leaves it
  /// null so the widget builds its own repository from the service locator.
  final ProductBiViewModel? viewModel;

  const ProductBiTable({super.key, this.viewModel});

  @override
  State<ProductBiTable> createState() => _ProductBiTableState();
}

class _ProductBiTableState extends State<ProductBiTable> {
  static const double _rowHeight = 54;

  final ScrollController _horizontal = ScrollController();
  final ScrollController _vertical = ScrollController();

  late final ProductBiViewModel _viewModel;

  /// Active launch-date row filter. Either end can stay null, so the user can
  /// ask for "launched since X" or "launched up to Y" as well as a full range.
  DateTime? _launchedFrom;
  DateTime? _launchedTo;

  /// Keys of the columns the user chose to show. The leading row number stays
  /// visible; every other column can be toggled from the toolbar.
  final Set<String> _visibleKeys = {
    for (final group in _groups)
      for (final column in group.columns)
        if (column.key != _rowKey) column.key,
  };

  /// True while a PDF/Excel export is being built, so the toolbar can show a
  /// spinner and ignore a second tap.
  bool _isExporting = false;

  late final bool _ownsViewModel = widget.viewModel == null;

  @override
  void initState() {
    super.initState();
    _viewModel =
        widget.viewModel ??
        ProductBiViewModel(
          repository: ProductBiRepositoryImpl(
            products: getIt<ProductRepository>(),
            productManage: getIt<ProductManageRepository>(),
            dashboard: DashboardRepositoryImpl(),
            productRemote: ProductRemoteDataSource(),
          ),
        );
    _viewModel.addListener(_onViewModelChanged);
    _vertical.addListener(_onVerticalScroll);
    _viewModel.load();
  }

  @override
  void dispose() {
    _horizontal.dispose();
    _vertical.removeListener(_onVerticalScroll);
    _vertical.dispose();
    _viewModel.removeListener(_onViewModelChanged);
    if (_ownsViewModel) _viewModel.dispose();
    super.dispose();
  }

  void _onViewModelChanged() {
    if (mounted) setState(() {});
  }

  void _onVerticalScroll() {
    if (!_vertical.hasClients) return;
    final position = _vertical.position;
    if (position.pixels >= position.maxScrollExtent - 200) {
      _viewModel.loadMore();
    }
  }

  bool get _hasLaunchFilter => _launchedFrom != null || _launchedTo != null;

  /// Narrows the rows to products launched inside the chosen date range. A row
  /// with no launch date never matches an active filter.
  List<Map<String, String>> get _rows => _filter(_viewModel.rows);

  List<Map<String, String>> _filter(List<Map<String, String>> rows) {
    if (!_hasLaunchFilter) return rows;

    return [
      for (final row in rows)
        if (_matchesLaunchDate(row['launched'])) row,
    ];
  }

  bool _matchesLaunchDate(String? raw) {
    final value = DateTime.tryParse(raw ?? '');
    if (value == null) return false;
    if (_launchedFrom != null && value.isBefore(_launchedFrom!)) return false;
    if (_launchedTo != null && value.isAfter(_launchedTo!)) return false;
    return true;
  }

  /// The column groups reduced to the columns the user chose to show. The
  /// leading row-number column always stays. Groups left with no columns are
  /// dropped so the two-level header never shows an empty section.
  List<_BiGroup> get _visibleGroups => [
    for (final group in _groups)
      if (group.columns.any(
        (column) => column.key == _rowKey || _visibleKeys.contains(column.key),
      ))
        _BiGroup(group.label, [
          for (final column in group.columns)
            if (column.key == _rowKey || _visibleKeys.contains(column.key))
              column,
        ]),
  ];

  /// The number of data columns, excluding the leading row number.
  int get _metricCount =>
      _visibleGroups.fold<int>(0, (sum, group) => sum + group.columns.length) -
      1;

  double get _tableWidth =>
      _visibleGroups.fold<double>(0, (sum, group) => sum + group.width);

  @override
  Widget build(BuildContext context) {
    final p = context.palette;

    if (_viewModel.isLoading && _viewModel.rows.isEmpty) {
      return Center(child: CircularProgressIndicator(color: p.primary));
    }
    if (_viewModel.hasError && _viewModel.rows.isEmpty) {
      return _buildError(p);
    }

    final rows = _rows;

    return Column(
      children: [
        _buildToolbar(p, rows.length),
        Expanded(child: _buildTable(p, rows)),
      ],
    );
  }

  // ---------------------------------------------------------------- toolbar

  Widget _buildToolbar(AppPalette p, int visibleRows) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: BoxDecoration(
        color: p.surface,
        border: Border(bottom: BorderSide(color: p.border)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: _buildLaunchFilterButton(),
                ),
              ),
              _buildColumnsButton(),
              const SizedBox(width: 8),
              _buildExportButton(p),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Text(
                  '$_metricCount ${context.l10n.t('metrics')} · '
                  '$visibleRows ${context.l10n.t('products')}',
                  style: TextStyle(
                    fontSize: AppTypography.labelSmallSize,
                    fontWeight: FontWeight.w600,
                    color: p.textSecondary,
                  ),
                ),
              ),
              GestureDetector(
                onTap: _openColumnPicker,
                behavior: HitTestBehavior.opaque,
                child: Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: Text(
                    '${context.l10n.t('Choose columns')} '
                    '($_metricCount)',
                    style: TextStyle(
                      fontSize: AppTypography.labelSmallSize,
                      fontWeight: FontWeight.w700,
                      color: p.accentText,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ------------------------------------------------------------ launch filter

  Widget _buildLaunchFilterButton() {
    return BiToolbarIconButton(
      icon: Icons.filter_alt_outlined,
      tooltip: context.l10n.t('Launch Date'),
      active: _hasLaunchFilter,
      onTap: _openLaunchFilter,
    );
  }

  Future<void> _openLaunchFilter() async {
    final range = await showModalBottomSheet<_LaunchRange>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.palette.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (context) =>
          _LaunchDateFilterSheet(from: _launchedFrom, to: _launchedTo),
    );
    if (!mounted || range == null) return;

    setState(() {
      _launchedFrom = range.from;
      _launchedTo = range.to;
    });
    _reloadForFilter();
  }

  /// A client-side filter must see the whole report, not just the pages
  /// scrolled so far, so it loads every row; clearing it returns to the lazy
  /// first page.
  void _reloadForFilter() {
    if (_hasLaunchFilter) {
      _viewModel.loadAll();
    } else {
      _viewModel.load();
    }
  }

  static String _formatDate(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  // ---------------------------------------------------------------- columns

  Widget _buildColumnsButton() {
    return BiToolbarIconButton(
      icon: Icons.view_column_outlined,
      tooltip: context.l10n.t('Choose columns'),
      accentIcon: true,
      onTap: _openColumnPicker,
    );
  }

  Future<void> _openColumnPicker() async {
    final picked = await showModalBottomSheet<Set<String>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.palette.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (context) => _ColumnPickerSheet(selected: _visibleKeys),
    );
    if (!mounted || picked == null) return;

    setState(() {
      _visibleKeys
        ..clear()
        ..addAll(picked);
    });
  }

  // ------------------------------------------------------------------ export

  Widget _buildExportButton(AppPalette p) {
    return PopupMenuButton<ReportFormat>(
      enabled: !_isExporting,
      tooltip: context.l10n.t('Download'),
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
      child: Container(
        height: 38,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: p.primary,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_isExporting)
              const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            else
              const Icon(
                Icons.download_outlined,
                size: 16,
                color: Colors.white,
              ),
            const SizedBox(width: 6),
            Text(
              context.l10n.t('Export'),
              style: TextStyle(
                fontSize: AppTypography.labelMediumSize,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Builds the column groups used by both formats. The leading row-number
  /// column is dropped: it is a screen aid, not report data.
  List<({String label, List<TableColumn> columns})> _exportSections() {
    return [
      for (final group in _visibleGroups)
        if (group.label != 'No.')
          (
            label: group.label,
            columns: [
              for (final column in group.columns) _exportColumn(column),
            ],
          ),
    ];
  }

  TableColumn _exportColumn(_BiColumn column) => TableColumn(
    label: column.label,
    jsonKey: column.key,
    width: column.width,
    align: column.numeric ? TableColumnAlign.right : TableColumnAlign.left,
    kind: _numberKeys.contains(column.key)
        ? TableValueKind.number
        : TableValueKind.text,
  );

  TableColumn _localized(TableColumn column) => TableColumn(
    label: context.l10n.t(column.label),
    jsonKey: column.jsonKey,
    width: column.width,
    align: column.align,
    kind: column.kind,
    wrap: column.wrap,
  );

  List<DashboardTableRow> _exportRows(
    List<TableColumn> columns,
    List<Map<String, String>> rows,
  ) {
    return [
      for (final row in rows)
        DashboardTableRow({
          for (final column in columns)
            column.fieldKey: _numberKeys.contains(column.jsonKey)
                ? (double.tryParse(
                        (row[column.jsonKey] ?? '').replaceAll(',', ''),
                      ) ??
                      0)
                : (row[column.jsonKey] ?? ''),
        }),
    ];
  }

  Future<void> _export(ReportFormat format) async {
    if (_isExporting) return;

    if (_metricCount == 0) {
      showErrorMessage(
        context,
        context.l10n.t('Choose at least one column to export.'),
      );
      return;
    }

    setState(() => _isExporting = true);
    try {
      // A lazy table has only fetched the pages scrolled so far; an export
      // must cover the whole report.
      final rows = _filter(await _viewModel.fetchAllRows());
      if (!mounted) return;
      if (rows.isEmpty) {
        showErrorMessage(
          context,
          context.l10n.t('There is nothing to export.'),
        );
        return;
      }

      final sections = _exportSections();
      final flatColumns = [for (final section in sections) ...section.columns];
      final exportRows = _exportRows(flatColumns, rows);
      final title = context.l10n.t('Product Intelligence');
      final period = context.l10n.t('All time');

      final bytes = format == ReportFormat.pdf
          ? await ProductBiExport.buildPdf(
              title: title,
              periodLabel: period,
              identityColumns: [
                for (final column in sections.first.columns)
                  if (column.jsonKey == 'id' || column.jsonKey == 'name')
                    _localized(column),
              ],
              sections: [
                for (final section in sections)
                  ProductBiSection(
                    label: context.l10n.t(section.label),
                    columns: [
                      for (final column in section.columns)
                        if (column.jsonKey != 'id' && column.jsonKey != 'name')
                          _localized(column),
                    ],
                  ),
              ],
              rows: exportRows,
            )
          : await DashboardTableExport.build(
              format: format,
              spec: DashboardTableSpec(
                title: 'Product Intelligence',
                endpoint: '',
                columns: flatColumns,
              ),
              headers: [
                for (final column in flatColumns) context.l10n.t(column.label),
              ],
              rows: exportRows,
              title: title,
              periodLabel: period,
            );
      if (!mounted) return;

      final now = DateTime.now();
      final stamp =
          '${now.year.toString().padLeft(4, '0')}'
          '${now.month.toString().padLeft(2, '0')}'
          '${now.day.toString().padLeft(2, '0')}';
      final filename =
          'product_intelligence_$stamp.'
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

  // ------------------------------------------------------------------ table

  Widget _buildTable(AppPalette p, List<Map<String, String>> rows) {
    return Container(
      margin: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: p.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: rows.isEmpty
          ? _buildEmpty(p)
          : LayoutBuilder(
              builder: (context, constraints) {
                return Scrollbar(
                  controller: _horizontal,
                  thumbVisibility: true,
                  scrollbarOrientation: ScrollbarOrientation.bottom,
                  notificationPredicate: (notification) =>
                      notification.metrics.axis == Axis.horizontal,
                  child: SingleChildScrollView(
                    controller: _horizontal,
                    scrollDirection: Axis.horizontal,
                    child: SizedBox(
                      width: _tableWidth,
                      height: constraints.maxHeight,
                      child: Column(
                        children: [
                          _buildHeader(p),
                          Expanded(
                            child: ListView.builder(
                              controller: _vertical,
                              itemCount:
                                  rows.length +
                                  (_viewModel.isLoadingMore ? 1 : 0),
                              itemExtent: _rowHeight,
                              padding: const EdgeInsets.only(bottom: 12),
                              itemBuilder: (context, index) {
                                if (index == rows.length) {
                                  return BiLoadingMoreRow(palette: p);
                                }
                                return _buildDataRow(p, rows, index);
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
    );
  }

  Widget _buildHeader(AppPalette p) {
    final groups = _visibleGroups;

    return Container(
      decoration: BoxDecoration(
        color: p.surfaceAlt,
        border: Border(bottom: BorderSide(color: p.border)),
      ),
      child: Column(
        children: [
          SizedBox(
            height: 32,
            child: Row(
              children: [
                for (var group = 0; group < groups.length; group++)
                  _buildGroupHeaderCell(p, group, groups[group]),
              ],
            ),
          ),
          Divider(height: 1, color: p.border),
          SizedBox(
            height: 50,
            child: Row(
              children: [
                for (var group = 0; group < groups.length; group++)
                  for (
                    var column = 0;
                    column < groups[group].columns.length;
                    column++
                  )
                    _buildColumnHeaderCell(
                      p,
                      groups[group].columns[column],
                      first: column == 0 && group > 0,
                    ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGroupHeaderCell(AppPalette p, int index, _BiGroup group) {
    final accent = _groupAccent(p, index);

    return Container(
      width: group.width,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        border: Border(
          left: BorderSide(color: index == 0 ? Colors.transparent : p.border),
        ),
      ),
      alignment: Alignment.centerLeft,
      child: Row(
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(color: accent, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              context.l10n.t(group.label).toUpperCase(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.8,
                color: accent,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildColumnHeaderCell(
    AppPalette p,
    _BiColumn column, {
    required bool first,
  }) {
    return Container(
      width: column.width,
      padding: const EdgeInsets.only(left: 12, right: 4, top: 6, bottom: 6),
      decoration: BoxDecoration(
        border: Border(
          left: BorderSide(color: first ? p.border : Colors.transparent),
        ),
      ),
      alignment: column.numeric ? Alignment.centerRight : Alignment.centerLeft,
      child: Text(
        context.l10n.t(column.label),
        textAlign: column.numeric ? TextAlign.right : TextAlign.left,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.1,
          height: 1.2,
          color: p.textSecondary,
        ),
      ),
    );
  }

  Widget _buildDataRow(
    AppPalette p,
    List<Map<String, String>> rows,
    int index,
  ) {
    final row = rows[index];
    final groups = _visibleGroups;
    final background = index.isEven
        ? p.surface
        : p.chipBg.withValues(alpha: 0.45);

    return Container(
      height: _rowHeight,
      decoration: BoxDecoration(
        color: background,
        border: Border(
          bottom: BorderSide(color: p.border.withValues(alpha: 0.6)),
        ),
      ),
      child: Row(
        children: [
          for (var group = 0; group < groups.length; group++)
            for (
              var column = 0;
              column < groups[group].columns.length;
              column++
            )
              _buildDataCell(
                p,
                groups[group].columns[column],
                row,
                index,
                first: column == 0 && group > 0,
              ),
        ],
      ),
    );
  }

  Widget _buildDataCell(
    AppPalette p,
    _BiColumn column,
    Map<String, String> row,
    int index, {
    required bool first,
  }) {
    final isRowNumber = column.key == _rowKey;
    final value = isRowNumber ? '${index + 1}' : (row[column.key] ?? '');
    final valueColor = isRowNumber
        ? p.textMuted
        : _valueColor(column.key, value, row, p);

    return Container(
      width: column.width,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        border: Border(
          left: BorderSide(color: first ? p.border : Colors.transparent),
        ),
      ),
      alignment: column.numeric ? Alignment.centerRight : Alignment.centerLeft,
      child: Text(
        value,
        textAlign: column.numeric ? TextAlign.right : TextAlign.left,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: AppTypography.labelMediumSize,
          color: valueColor ?? p.textPrimary,
          fontWeight: isRowNumber
              ? FontWeight.w500
              : (column.numeric ? FontWeight.w600 : FontWeight.w500),
        ),
      ),
    );
  }

  Widget _buildEmpty(AppPalette p) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.search_off, size: 34, color: p.textMuted),
            const SizedBox(height: 10),
            Text(
              context.l10n.t('No products match the launch date filter.'),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: AppTypography.bodySmallSize,
                color: p.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildError(AppPalette p) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.cloud_off_outlined, size: 34, color: p.textMuted),
            const SizedBox(height: 10),
            Text(
              _viewModel.errorMessage ??
                  context.l10n.t('Failed to load product intelligence'),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: AppTypography.bodySmallSize,
                color: p.textSecondary,
              ),
            ),
            const SizedBox(height: 14),
            OutlinedButton(
              onPressed: _viewModel.load,
              child: Text(context.l10n.t('Retry')),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------- colours

  /// Each header group gets its own accent so the eye can find a section in a
  /// four-thousand-pixel-wide table. The tokens are all palette status/accent
  /// colours, so they stay legible in both brightnesses.
  Color _groupAccent(AppPalette p, int index) => switch (index) {
    0 => p.textMuted,
    1 => p.accentText,
    2 => p.successFg,
    3 => p.warningFg,
    4 => p.infoFg,
    5 => p.textSecondary,
    _ => p.dangerFg,
  };

  /// Small semantic touches that a BI reader scans for without reading the
  /// number: negative growth, stock under its reorder level, and a high return
  /// rate. Everything else uses the normal text colour.
  Color? _valueColor(
    String key,
    String value,
    Map<String, String> row,
    AppPalette p,
  ) {
    switch (key) {
      case 'growth':
        if (value.trim().isEmpty) return null;
        return value.startsWith('-') ? p.dangerFg : p.successFg;
      case 'stock':
        final stock = int.tryParse(value.replaceAll(',', ''));
        final reorder = int.tryParse(
          (row['reorder'] ?? '').replaceAll(',', ''),
        );
        if (stock != null && reorder != null && stock < reorder) {
          return p.dangerFg;
        }
        return null;
      case 'returnRate':
        final rate = double.tryParse(value.replaceAll('%', ''));
        if (rate != null && rate >= 3.5) return p.warningFg;
        return null;
      default:
        return null;
    }
  }

  // -------------------------------------------------------------- data model

  static const String _rowKey = 'row';

  /// Columns whose values are whole numbers that Excel should be able to sum.
  /// Percentages, the rating and shipping time stay text so their suffix or
  /// decimal place is preserved.
  static const Set<String> _numberKeys = {
    'oldPrice',
    'currentPrice',
    'oldCost',
    'currentCost',
    'profitUnit',
    'stock',
    'reorder',
    'unitsSold',
    'totalCustomers',
    'transportCost',
    'revenue',
    'profit',
    'popularity',
    'totalQtyForever',
    'avgSellingPrice',
    'totalDiscount',
    'reorderedStock',
    'daysInventory',
  };

  static const List<_BiGroup> _groups = [
    _BiGroup('No.', [
      _BiColumn(key: _rowKey, label: '#', width: 56, numeric: true),
    ]),
    _BiGroup('Product', [
      _BiColumn(key: 'id', label: 'Product ID', width: 110),
      _BiColumn(key: 'name', label: 'Product Name', width: 230),
      _BiColumn(key: 'category', label: 'Category', width: 120),
      _BiColumn(key: 'brand', label: 'Brand', width: 100),
      _BiColumn(key: 'sku', label: 'SKU', width: 150),
      _BiColumn(key: 'barcode', label: 'Barcode', width: 150),
      _BiColumn(key: 'package', label: 'Package', width: 100),
      _BiColumn(key: 'status', label: 'Product Status', width: 130),
      _BiColumn(key: 'launched', label: 'Launch Date', width: 120),
      _BiColumn(key: 'expiry', label: 'Expiry Date', width: 120),
    ]),
    _BiGroup('Pricing', [
      _BiColumn(key: 'oldPrice', label: 'Old Price', width: 110, numeric: true),
      _BiColumn(
        key: 'currentPrice',
        label: 'Current Price',
        width: 120,
        numeric: true,
      ),
      _BiColumn(
        key: 'oldCost',
        label: 'Old Cost Price',
        width: 120,
        numeric: true,
      ),
      _BiColumn(
        key: 'currentCost',
        label: 'Current Cost Price',
        width: 130,
        numeric: true,
      ),
      _BiColumn(key: 'discount', label: 'Discount', width: 90, numeric: true),
      _BiColumn(key: 'taxRate', label: 'Tax Rate', width: 90, numeric: true),
      _BiColumn(
        key: 'margin',
        label: 'Profit Margin (%)',
        width: 140,
        numeric: true,
      ),
      _BiColumn(
        key: 'profitUnit',
        label: 'Profit per Unit',
        width: 130,
        numeric: true,
      ),
      _BiColumn(
        key: 'priceChange',
        label: 'Price Change (%)',
        width: 130,
        numeric: true,
      ),
      _BiColumn(key: 'markup', label: 'Markup (%)', width: 110, numeric: true),
      _BiColumn(
        key: 'avgSellingPrice',
        label: 'Average Selling Price',
        width: 160,
        numeric: true,
      ),
      _BiColumn(
        key: 'totalDiscount',
        label: 'Total Discount Amount',
        width: 160,
        numeric: true,
      ),
    ]),
    _BiGroup('Inventory', [
      _BiColumn(key: 'stock', label: 'Stock Level', width: 100, numeric: true),
      _BiColumn(
        key: 'reorder',
        label: 'Reorder Level',
        width: 110,
        numeric: true,
      ),
      _BiColumn(
        key: 'reorderedStock',
        label: 'Reordered Stock',
        width: 130,
        numeric: true,
      ),
      _BiColumn(
        key: 'totalQtyForever',
        label: 'Total Quantity (Forever)',
        width: 170,
        numeric: true,
      ),
      _BiColumn(
        key: 'unitsSold',
        label: 'Total Quantity Sold',
        width: 150,
        numeric: true,
      ),
      _BiColumn(key: 'supplier', label: 'Supplier ID', width: 110),
      _BiColumn(
        key: 'turnover',
        label: 'Inventory Turnover',
        width: 140,
        numeric: true,
      ),
      _BiColumn(
        key: 'daysInventory',
        label: 'Days of Inventory',
        width: 140,
        numeric: true,
      ),
      _BiColumn(key: 'lastRestock', label: 'Last Restock Date', width: 140),
    ]),
    _BiGroup('Customer', [
      _BiColumn(
        key: 'customerGroup',
        label: 'Most Common Customer Group',
        width: 200,
      ),
      _BiColumn(key: 'location', label: 'Customer Location', width: 150),
      _BiColumn(key: 'gender', label: 'Customer Gender', width: 130),
      _BiColumn(
        key: 'totalCustomers',
        label: 'Total Customers',
        width: 130,
        numeric: true,
      ),
      _BiColumn(
        key: 'repeatRate',
        label: 'Repeat Purchase Rate',
        width: 160,
        numeric: true,
      ),
      _BiColumn(
        key: 'avgPurchaseQty',
        label: 'Average Purchase Quantity',
        width: 180,
        numeric: true,
      ),
    ]),
    _BiGroup('Logistics', [
      _BiColumn(
        key: 'transportCost',
        label: 'Transport Cost',
        width: 120,
        numeric: true,
      ),
      _BiColumn(key: 'transportMethod', label: 'Transport Method', width: 140),
      _BiColumn(
        key: 'shippingTime',
        label: 'Average Shipping Time',
        width: 170,
      ),
    ]),
    _BiGroup('Performance', [
      _BiColumn(
        key: 'revenue',
        label: 'Total Revenue',
        width: 150,
        numeric: true,
      ),
      _BiColumn(
        key: 'profit',
        label: 'Total Profit',
        width: 140,
        numeric: true,
      ),
      _BiColumn(
        key: 'returnRate',
        label: 'Return Rate',
        width: 100,
        numeric: true,
      ),
      _BiColumn(key: 'seasonalDemand', label: 'Seasonal Demand', width: 140),
      _BiColumn(
        key: 'popularity',
        label: 'Popularity Score',
        width: 130,
        numeric: true,
      ),
      _BiColumn(
        key: 'growth',
        label: 'Sales Growth (%)',
        width: 130,
        numeric: true,
      ),
      _BiColumn(
        key: 'avgDailySales',
        label: 'Average Daily Sales',
        width: 150,
        numeric: true,
      ),
      _BiColumn(
        key: 'rating',
        label: 'Customer Rating',
        width: 120,
        numeric: true,
      ),
    ]),
  ];
}

class _BiGroup {
  final String label;
  final List<_BiColumn> columns;

  const _BiGroup(this.label, this.columns);

  double get width =>
      columns.fold<double>(0, (sum, column) => sum + column.width);
}

class _BiColumn {
  final String key;
  final String label;
  final double width;
  final bool numeric;

  const _BiColumn({
    required this.key,
    required this.label,
    required this.width,
    this.numeric = false,
  });
}

class _LaunchRange {
  final DateTime? from;
  final DateTime? to;

  const _LaunchRange({this.from, this.to});
}

/// Bottom sheet that edits the launch-date row filter. Either end may be left
/// empty, so one-sided ranges work too.
class _LaunchDateFilterSheet extends StatefulWidget {
  final DateTime? from;
  final DateTime? to;

  const _LaunchDateFilterSheet({this.from, this.to});

  @override
  State<_LaunchDateFilterSheet> createState() => _LaunchDateFilterSheetState();
}

class _LaunchDateFilterSheetState extends State<_LaunchDateFilterSheet> {
  DateTime? _from;
  DateTime? _to;

  @override
  void initState() {
    super.initState();
    _from = widget.from;
    _to = widget.to;
  }

  Future<void> _pickDate({required bool from}) async {
    final p = context.palette;
    final picked = await showDatePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      initialDate: (from ? _from : _to) ?? DateTime.now(),
      helpText: context.l10n.t('Launch Date'),
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: Theme.of(
            context,
          ).colorScheme.copyWith(primary: p.primary),
        ),
        child: child!,
      ),
    );
    if (picked == null) return;

    setState(() {
      if (from) {
        _from = picked;
      } else {
        _to = DateTime(picked.year, picked.month, picked.day, 23, 59, 59, 999);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      context.l10n.t('Launch Date'),
                      style: TextStyle(
                        fontSize: AppTypography.titleSmallSize,
                        fontWeight: FontWeight.w700,
                        color: p.textPrimary,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: Icon(Icons.close, size: 20, color: p.textMuted),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              _dateField(
                p,
                context.l10n.t('From'),
                _from,
                () => _pickDate(from: true),
                () => setState(() => _from = null),
              ),
              const SizedBox(height: 12),
              _dateField(
                p,
                context.l10n.t('Until'),
                _to,
                () => _pickDate(from: false),
                () => setState(() => _to = null),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () =>
                          Navigator.of(context).pop(const _LaunchRange()),
                      child: Text(context.l10n.t('Clear')),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      onPressed: () => Navigator.of(
                        context,
                      ).pop(_LaunchRange(from: _from, to: _to)),
                      child: Text(context.l10n.t('Apply')),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _dateField(
    AppPalette p,
    String label,
    DateTime? value,
    VoidCallback onTap,
    VoidCallback onClear,
  ) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
        decoration: BoxDecoration(
          color: p.surfaceAlt,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: p.border),
        ),
        child: Row(
          children: [
            Icon(Icons.event_outlined, size: 18, color: p.textMuted),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: AppTypography.labelMediumSize,
                  color: p.textMuted,
                ),
              ),
            ),
            Text(
              value == null
                  ? context.l10n.t('Any')
                  : _ProductBiTableState._formatDate(value),
              style: TextStyle(
                fontSize: AppTypography.labelMediumSize,
                fontWeight: FontWeight.w600,
                color: p.textPrimary,
              ),
            ),
            if (value != null) ...[
              const SizedBox(width: 8),
              GestureDetector(
                onTap: onClear,
                behavior: HitTestBehavior.opaque,
                child: Icon(Icons.close, size: 14, color: p.textMuted),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Bottom sheet that chooses which Product-table columns are visible. The
/// leading row-number column is not listed: it is a reading aid and always
/// stays.
class _ColumnPickerSheet extends StatefulWidget {
  final Set<String> selected;

  const _ColumnPickerSheet({required this.selected});

  @override
  State<_ColumnPickerSheet> createState() => _ColumnPickerSheetState();
}

class _ColumnPickerSheetState extends State<_ColumnPickerSheet> {
  late final Set<String> _selected = {...widget.selected};

  static final Set<String> _selectableKeys = {
    for (final group in _ProductBiTableState._groups)
      for (final column in group.columns)
        if (column.key != _ProductBiTableState._rowKey) column.key,
  };

  bool get _allSelected => _selected.length == _selectableKeys.length;

  void _toggle(String key, bool selected) {
    setState(() {
      if (selected) {
        _selected.add(key);
      } else {
        _selected.remove(key);
      }
    });
  }

  void _toggleAll() {
    setState(() {
      if (_allSelected) {
        _selected.clear();
      } else {
        _selected.addAll(_selectableKeys);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;

    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.8,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 12, 6),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      context.l10n.t('Choose columns'),
                      style: TextStyle(
                        fontSize: AppTypography.titleSmallSize,
                        fontWeight: FontWeight.w700,
                        color: p.textPrimary,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: _toggleAll,
                    child: Text(
                      _allSelected
                          ? context.l10n.t('Hide all')
                          : context.l10n.t('Show all'),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: Icon(Icons.close, size: 20, color: p.textMuted),
                  ),
                ],
              ),
            ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                children: [
                  for (final group in _ProductBiTableState._groups)
                    if (group.label != 'No.') ...[
                      Padding(
                        padding: const EdgeInsets.only(top: 10, bottom: 2),
                        child: Text(
                          context.l10n.t(group.label).toUpperCase(),
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.8,
                            color: _groupAccent(p, group),
                          ),
                        ),
                      ),
                      for (final column in group.columns)
                        _ColumnToggle(
                          label: context.l10n.t(column.label),
                          selected: _selected.contains(column.key),
                          palette: p,
                          onChanged: (value) => _toggle(column.key, value),
                        ),
                    ],
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
              child: FilledButton(
                onPressed: () => Navigator.of(context).pop({..._selected}),
                child: Text(context.l10n.t('Apply')),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Color _groupAccent(AppPalette p, _BiGroup group) {
    final index = _ProductBiTableState._groups.indexOf(group);
    return switch (index) {
      0 => p.textMuted,
      1 => p.accentText,
      2 => p.successFg,
      3 => p.warningFg,
      4 => p.infoFg,
      5 => p.textSecondary,
      _ => p.dangerFg,
    };
  }
}

class _ColumnToggle extends StatelessWidget {
  final String label;
  final bool selected;
  final AppPalette palette;
  final ValueChanged<bool> onChanged;

  const _ColumnToggle({
    required this.label,
    required this.selected,
    required this.palette,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final p = palette;

    return InkWell(
      onTap: () => onChanged(!selected),
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        child: Row(
          children: [
            Checkbox(
              value: selected,
              onChanged: (value) => onChanged(value ?? false),
              activeColor: p.primary,
              visualDensity: VisualDensity.compact,
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            const SizedBox(width: 4),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: AppTypography.labelMediumSize,
                  color: p.textPrimary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
