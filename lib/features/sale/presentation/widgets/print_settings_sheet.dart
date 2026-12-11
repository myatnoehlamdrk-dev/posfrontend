import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import 'package:posfrontend/features/sale/presentation/widgets/bluetooth_printer_picker.dart';
import 'package:posfrontend/features/settings/domain/entities/printer_profile.dart';
import 'package:posfrontend/shared/l10n/l10n_x.dart';
import 'package:posfrontend/shared/services/bluetooth_printer_candidate.dart';
import 'package:posfrontend/shared/services/receipt_print_service.dart';
import 'package:posfrontend/shared/services/sale_output_service.dart';
import 'package:posfrontend/shared/services/thermal_printer_transport.dart';
import 'package:posfrontend/shared/services/usb_printer_candidate.dart';
import 'package:posfrontend/shared/services/usb_printer_transport.dart';
import 'package:posfrontend/shared/services/usb_setup_download.dart';
import 'package:posfrontend/shared/services/wifi_bridge_download.dart';
import 'package:posfrontend/shared/theme/app_colors.dart';
import 'package:posfrontend/shared/theme/app_palette.dart';
import 'package:posfrontend/shared/theme/app_typography.dart';
import 'package:posfrontend/shared/theme/palette_x.dart';
import 'package:posfrontend/shared/widgets/snackbar_helper.dart';

/// The post-sale output chooser, shared by New Sale and Quick Sale.
///
/// Both surfaces write the same [SalePrintSettings] keys, so the operator only
/// has to set the printer once. Keeping the sheet here rather than inside New
/// Sale means the quick till can offer the exact same choices instead of
/// quietly inheriting whatever New Sale last saved.
class PrintSettingsSheet extends StatefulWidget {
  const PrintSettingsSheet({super.key, this.onChanged});

  /// Called after every change so a host screen can refresh any label that
  /// shows the current output without reopening the sheet.
  final ValueChanged<SalePrintSettings>? onChanged;

  static Future<void> show(
    BuildContext context, {
    ValueChanged<SalePrintSettings>? onChanged,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => PrintSettingsSheet(onChanged: onChanged),
    );
  }

  @override
  State<PrintSettingsSheet> createState() => _PrintSettingsSheetState();
}

class _PrintSettingsSheetState extends State<PrintSettingsSheet> {
  AppPalette get _p => context.palette;
  Color get _titleColor => _p.textPrimary;
  Color get _mutedColor => _p.textSecondary;
  Color get _borderColor => _p.border;
  Color get _accentColor => AppColors.brandPurple;

  SalePrintSettings _settings = const SalePrintSettings(
    output: SalePrintSettings.outputPdf,
    paperSize: '58mm',
    windowPaperSize: SalePrintSettings.defaultWindowPaperSize,
  );
  PrinterProfile? _wifiPrinter;
  UsbPrinterCandidate? _usbPrinter;
  late Future<bool> _bridgeProbe;

  @override
  void initState() {
    super.initState();
    _bridgeProbe = ThermalPrinterTransport.pingWifiBridge();
    _load();
  }

  Future<void> _load() async {
    final settings = await SalePrintSettings.load();
    final printer = await SaleOutputService.defaultNetworkPrinter();
    final usb = UsbPrinterTransport.isSupported
        ? await UsbPrinterTransport.loadSelected()
        : null;
    if (!mounted) return;
    setState(() {
      _settings = settings;
      _wifiPrinter = printer;
      _usbPrinter = usb;
    });
  }

  /// Persists the live values and tells the host, so a sale finished after the
  /// sheet closes follows exactly what the operator just picked.
  Future<void> _persist() async {
    await SalePrintSettings.setOutput(_settings.output);
    await SalePrintSettings.setPaperSize(_settings.paperSize);
    await SalePrintSettings.setWindowPaperSize(_settings.windowPaperSize);
    await SalePrintSettings.setBluetoothPrinter(
      address: _settings.btPrinterAddress,
      name: _settings.btPrinterName,
    );
    if (!mounted) return;
    widget.onChanged?.call(_settings);
  }

  SalePrintSettings get _current => _settings;

  void _update({
    String? output,
    String? paperSize,
    String? windowPaperSize,
    String? btPrinterAddress,
    String? btPrinterName,
    UsbPrinterCandidate? usbPrinter,
  }) {
    setState(() {
      _settings = SalePrintSettings(
        output: output ?? _settings.output,
        paperSize: paperSize ?? _settings.paperSize,
        windowPaperSize: windowPaperSize ?? _settings.windowPaperSize,
        btPrinterAddress: btPrinterAddress ?? _settings.btPrinterAddress,
        btPrinterName: btPrinterName ?? _settings.btPrinterName,
      );
      if (usbPrinter != null) _usbPrinter = usbPrinter;
    });
    _persist();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Container(
        padding: const EdgeInsets.all(20),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: _borderColor,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    context.l10n.t('Print Settings'),
                    style: TextStyle(
                      fontSize: AppTypography.titleSmallSize,
                      fontWeight: FontWeight.w600,
                      color: _titleColor,
                    ),
                  ),
                  GestureDetector(
                    onTap: () => Navigator.pop(context),
                    child: Icon(Icons.close, color: _mutedColor),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              _sectionTitle('Output'),
              const SizedBox(height: 10),
              _outputOption(
                title: context.l10n.t('PDF'),
                subtitle: context.l10n.t('Save PDF file after sale'),
                value: SalePrintSettings.outputPdf,
                icon: Icons.picture_as_pdf,
              ),
              const SizedBox(height: 8),
              _outputOption(
                title: context.l10n.t('Window Print'),
                subtitle: context.l10n.t(
                  kIsWeb
                      ? 'Wi-Fi printer via bridge / print dialog fallback'
                      : 'Network thermal printer / print dialog',
                ),
                value: SalePrintSettings.outputWindow,
                icon: Icons.print,
              ),
              const SizedBox(height: 8),
              // WebUSB is the browser's only direct thermal path, so on the
              // web build it sits above the pair the browser cannot reach.
              if (UsbPrinterTransport.isSupported) ...[
                _outputOption(
                  title: context.l10n.t('USB'),
                  subtitle: context.l10n.t(
                    'Print directly to a USB thermal printer',
                  ),
                  value: SalePrintSettings.outputUsb,
                  icon: Icons.usb,
                ),
                const SizedBox(height: 8),
              ],
              _outputOption(
                title: context.l10n.t('Bluetooth'),
                subtitle: context.l10n.t(
                  'Print directly to a Bluetooth thermal printer',
                ),
                value: SalePrintSettings.outputBluetooth,
                icon: Icons.bluetooth,
                enabled: ThermalPrinterTransport.isSupported,
              ),
              const SizedBox(height: 8),
              _outputOption(
                title: context.l10n.t('Wi-Fi'),
                subtitle: context.l10n.t(
                  kIsWeb
                      ? 'Print to a network thermal printer via the local bridge'
                      : 'Print directly to a network thermal printer',
                ),
                value: SalePrintSettings.outputWifi,
                icon: Icons.wifi,
                enabled: ThermalPrinterTransport.isWifiSupported,
              ),
              if (kIsWeb &&
                  (_current.output == SalePrintSettings.outputWifi ||
                      _current.output == SalePrintSettings.outputWindow)) ...[
                const SizedBox(height: 10),
                _bridgeStatusSection(),
              ],
              if (!ThermalPrinterTransport.isWifiSupported &&
                  !UsbPrinterTransport.isSupported) ...[
                const SizedBox(height: 10),
                Text(
                  context.l10n.t('Thermal printing is not available here'),
                  style: TextStyle(
                    fontSize: AppTypography.labelSmallSize,
                    color: _mutedColor,
                  ),
                ),
              ],
              if (_current.output == SalePrintSettings.outputUsb) _usbSection(),
              if (_current.output == SalePrintSettings.outputBluetooth)
                _bluetoothSection(),
              if (_current.output == SalePrintSettings.outputWifi)
                _wifiSection(),
              // Both Window Print and the direct thermal outputs produce a
              // real receipt, so both get the chooser. Window Print keeps its
              // own saved size (80mm by default).
              if (_current.output != SalePrintSettings.outputPdf)
                _paperSizeSection(),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sectionTitle(String key) => Text(
    context.l10n.t(key),
    style: TextStyle(
      fontSize: AppTypography.bodySmallSize,
      fontWeight: FontWeight.w600,
      color: _titleColor,
    ),
  );

  /// One output choice. Disabled thermal options stay visible so the choice
  /// reads as deliberate rather than mysteriously missing.
  Widget _outputOption({
    required String title,
    required String subtitle,
    required String value,
    required IconData icon,
    bool enabled = true,
  }) {
    final isSelected = _current.output == value;
    return GestureDetector(
      onTap: enabled ? () => _update(output: value) : null,
      child: Opacity(
        opacity: enabled ? 1 : 0.45,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: isSelected ? _p.selectionTint : _p.surface,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: isSelected ? _accentColor : _borderColor),
          ),
          child: Row(
            children: [
              Icon(
                icon,
                color: isSelected ? _accentColor : _mutedColor,
                size: 20,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: AppTypography.bodySmallSize,
                        fontWeight: FontWeight.w500,
                        color: isSelected ? _accentColor : _titleColor,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: AppTypography.labelSmallSize,
                        color: _mutedColor,
                      ),
                    ),
                  ],
                ),
              ),
              if (isSelected)
                Icon(Icons.check_circle, color: _accentColor, size: 20),
            ],
          ),
        ),
      ),
    );
  }

  /// Which USB printer the USB output prints to — remembered so the sheet can
  /// show the selection without re-opening the chooser.
  Widget _usbSection() {
    final chosen = _usbPrinter != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 20),
        _sectionTitle('USB Printer'),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: _p.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: _borderColor),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: _p.chipBg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  Icons.usb,
                  color: chosen ? _accentColor : _mutedColor,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      chosen
                          ? _usbPrinter!.name
                          : context.l10n.t('No printer selected'),
                      style: TextStyle(
                        fontSize: AppTypography.bodySmallSize,
                        fontWeight: FontWeight.w600,
                        color: _titleColor,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      chosen
                          ? 'id:${_usbPrinter!.vendorId.toRadixString(16).padLeft(4, '0')}:${_usbPrinter!.productId.toRadixString(16).padLeft(4, '0')}'
                          : context.l10n.t('Plug in the printer, then choose'),
                      style: TextStyle(
                        fontSize: AppTypography.labelSmallSize,
                        color: _mutedColor,
                      ),
                    ),
                  ],
                ),
              ),
              TextButton(
                onPressed: _pickUsbPrinter,
                child: Text(
                  context.l10n.t(chosen ? 'Change' : 'Choose'),
                  style: TextStyle(
                    color: _accentColor,
                    fontWeight: FontWeight.w600,
                    fontSize: AppTypography.labelMediumSize,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (UsbPrinterTransport.isSupported)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: _openUsbSetupDownload,
              icon: const Icon(Icons.download_rounded, size: 16),
              label: Text(
                context.l10n.t('Download USB setup for this computer'),
                style: TextStyle(
                  color: _accentColor,
                  fontWeight: FontWeight.w600,
                  fontSize: AppTypography.labelMediumSize,
                ),
              ),
            ),
          ),
      ],
    );
  }

  Future<void> _openUsbSetupDownload() async {
    final ok = await UsbSetupDownload.open();
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.l10n.t('The download could not be started. Try again.'),
          ),
        ),
      );
    }
  }

  /// Must stay on the tap's user gesture — Chrome rejects [requestDevice]
  /// after an await.
  Future<void> _pickUsbPrinter() async {
    final sheetCtx = context;
    try {
      final picked = await UsbPrinterTransport.requestDevice();
      if (!sheetCtx.mounted) return;
      // Choosing a USB printer is an explicit intent to print to it.
      _update(output: SalePrintSettings.outputUsb, usbPrinter: picked);
    } catch (e) {
      if (!sheetCtx.mounted) return;
      showErrorDetail(sheetCtx, e.toString());
    }
  }

  /// Which Bluetooth printer the Bluetooth output prints to — remembered,
  /// not re-discovered, so the sheet can say what is selected even with the
  /// adapter off.
  Widget _bluetoothSection() {
    final chosen = _current.btPrinterAddress.isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 20),
        _sectionTitle('Bluetooth Printer'),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: _p.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: _borderColor),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: _p.chipBg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  Icons.bluetooth,
                  color: chosen ? _accentColor : _mutedColor,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      chosen && _current.btPrinterName.isNotEmpty
                          ? _current.btPrinterName
                          : context.l10n.t('No printer selected'),
                      style: TextStyle(
                        fontSize: AppTypography.bodySmallSize,
                        fontWeight: FontWeight.w600,
                        color: _titleColor,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      chosen ? _current.btPrinterAddress : '',
                      style: TextStyle(
                        fontSize: AppTypography.labelSmallSize,
                        color: _mutedColor,
                      ),
                    ),
                  ],
                ),
              ),
              TextButton(
                onPressed: _pickBluetoothPrinter,
                child: Text(
                  context.l10n.t(chosen ? 'Change' : 'Choose'),
                  style: TextStyle(
                    color: _accentColor,
                    fontWeight: FontWeight.w600,
                    fontSize: AppTypography.labelMediumSize,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// Web-only: the browser cannot open a TCP socket itself, so Wi-Fi printing
  /// depends on the small localhost bridge running on this computer. Showing
  /// its state here turns "no paper" into an actionable setup step.
  Widget _bridgeStatusSection() {
    return FutureBuilder<bool>(
      future: _bridgeProbe,
      builder: (context, snapshot) {
        final running = snapshot.data == true;
        final checking = snapshot.connectionState == ConnectionState.waiting;
        final color = running ? Colors.green : _mutedColor;
        final status = checking
            ? context.l10n.t('Checking Wi-Fi print bridge...')
            : running
            ? context.l10n.t('Wi-Fi print bridge: running')
            : context.l10n.t(
                'Wi-Fi print bridge: not running. '
                'Download Wi-Fi setup and run it on this computer.',
              );
        return Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: _p.surface,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: _borderColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    running ? Icons.check_circle_outline : Icons.error_outline,
                    size: 16,
                    color: color,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      status,
                      style: TextStyle(
                        fontSize: AppTypography.labelSmallSize,
                        color: running ? _titleColor : _mutedColor,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              // The two actions sit side by side when they fit and stack when
              // they do not. A plain Row overflowed to the right on narrow
              // sheets (and with the longer translations), so each label is
              // allowed to shrink or wrap instead of pushing past the edge.
              Wrap(
                spacing: 4,
                runSpacing: 2,
                children: [
                  _bridgeAction(
                    icon: Icons.refresh,
                    label: context.l10n.t('Check again'),
                    onPressed: () {
                      setState(() {
                        _bridgeProbe = ThermalPrinterTransport.pingWifiBridge();
                      });
                    },
                  ),
                  _bridgeAction(
                    icon: Icons.download_rounded,
                    label: context.l10n.t('Download Wi-Fi setup'),
                    onPressed: _openWifiBridgeDownload,
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  /// A compact text-button row (icon + label) whose label yields to the
  /// available width instead of overflowing. [TextButton.icon] lays its label
  /// out unbounded, which is what pushed "Download Wi-Fi setup" past the right
  /// edge of the sheet.
  Widget _bridgeAction({
    required IconData icon,
    required String label,
    required VoidCallback onPressed,
  }) {
    return TextButton(
      onPressed: onPressed,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15),
          const SizedBox(width: 6),
          Flexible(child: Text(label)),
        ],
      ),
    );
  }

  Future<void> _openWifiBridgeDownload() async {
    final ok = await WifiBridgeDownload.open();
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.l10n.t('The download could not be started. Try again.'),
          ),
        ),
      );
    }
  }

  /// Where the Wi-Fi output prints: the default network printer from Printer
  /// settings, so the operator can confirm the till points at the right one.
  Widget _wifiSection() {
    final printer = _wifiPrinter;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 20),
        _sectionTitle('Network Printer'),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: _p.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: _borderColor),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: _p.chipBg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  Icons.wifi,
                  color: printer != null ? _accentColor : _mutedColor,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      printer != null
                          ? printer.name
                          : context.l10n.t('No printer configured'),
                      style: TextStyle(
                        fontSize: AppTypography.bodySmallSize,
                        fontWeight: FontWeight.w600,
                        color: _titleColor,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      printer != null
                          ? '${printer.host}:${printer.port}'
                          : context.l10n.t(
                              'Add a printer in Settings > Printers',
                            ),
                      style: TextStyle(
                        fontSize: AppTypography.labelSmallSize,
                        color: _mutedColor,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _paperSizeSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 20),
        _sectionTitle('Paper Size'),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(child: _paperSizeOption('58mm', Icons.crop_free)),
            const SizedBox(width: 10),
            Expanded(child: _paperSizeOption('80mm', Icons.aspect_ratio)),
          ],
        ),
      ],
    );
  }

  Future<void> _pickBluetoothPrinter() async {
    final picked = await showModalBottomSheet<BluetoothPrinterCandidate>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) =>
          BluetoothPrinterPicker(selectedAddress: _current.btPrinterAddress),
    );
    if (picked == null || !mounted) return;
    _update(btPrinterAddress: picked.address, btPrinterName: picked.name);
  }

  Widget _paperSizeOption(String label, IconData icon) {
    // The visible choice is the size this output will really print on. Write
    // it to the matching key so switching outputs does not overwrite a
    // different printer's roll size.
    final isSelected = _current.effectivePaperSize == label;
    return GestureDetector(
      onTap: () => _current.output == SalePrintSettings.outputWindow
          ? _update(windowPaperSize: label)
          : _update(paperSize: label),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isSelected ? _p.selectionTint : _p.surface,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: isSelected ? _accentColor : _borderColor),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              color: isSelected ? _accentColor : _mutedColor,
              size: 20,
            ),
            const SizedBox(width: 8),
            Text(
              label,
              style: TextStyle(
                fontSize: AppTypography.bodySmallSize,
                fontWeight: FontWeight.w500,
                color: isSelected ? _accentColor : _titleColor,
              ),
            ),
            if (isSelected) ...[
              const SizedBox(width: 6),
              Icon(Icons.check_circle, color: _accentColor, size: 18),
            ],
          ],
        ),
      ),
    );
  }
}
