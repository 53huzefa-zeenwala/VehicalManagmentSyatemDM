import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:dm_core/dm_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gal/gal.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:qr/qr.dart';
import 'package:share_plus/share_plus.dart';


// QR labels are drawn in the app from the API's label data (D-040). Outputs (D-057): Print (Android print dialog),
// Share as image, Save image to the gallery. Size: 50 × 70 mm stickers. One vehicle at a time, from its own page
// (the bulk QR Labels screen was removed, D-084).

const double _labelWmm = 50;
const double _labelHmm = 70;
const double _a4Wmm = 210;
const double _a4Hmm = 297;

/// One centred line of a label, [size] high, in [maxWidth]. Text too long for it gets smaller instead of being cut (a
/// registration must be readable in full); only below [minSize] does it end in "…".
TextPainter labelLine(String value, {required double size, required double maxWidth, required FontWeight weight, required Color color, double minSize = 0}) {
  TextPainter line(double size) => TextPainter(
    text: TextSpan(text: value, style: dmStyle(size, weight, color: color, tabular: true)),
    textAlign: TextAlign.center,
    textDirection: TextDirection.ltr,
    maxLines: 1,
    ellipsis: '…',
  );
  final full = line(size)..layout();
  if (full.width <= maxWidth) {
    return full;
  }
  final fitted = size * maxWidth / full.width * .99; // a hair under, for rounding
  return line(fitted < minSize ? minSize : fitted)..layout(maxWidth: maxWidth);
}

/// Draws one label in [rect]: brand line, QR, registration, category · type, and a thin cut border.
void paintLabel(Canvas canvas, Rect rect, QrLabel label) {
  final unit = rect.width / _labelWmm; // pixels per mm
  canvas
    ..drawRect(rect, Paint()..color = Colors.white)
    ..drawRect(
      rect.deflate(unit * .3),
      Paint()
        ..color = const Color(0xFFBFC9C6)
        ..style = PaintingStyle.stroke
        ..strokeWidth = unit * .25,
    );

  void text(String value, double top, double sizeMm, FontWeight weight, Color color, {double minSizeMm = 0}) {
    final painter = labelLine(
      value,
      size: sizeMm * unit,
      minSize: minSizeMm * unit,
      maxWidth: rect.width - 6 * unit,
      weight: weight,
      color: color,
    );
    // A shrunk line stays centred on the height a full-size one takes.
    final shrunk = sizeMm * unit - painter.text!.style!.fontSize!;
    painter.paint(canvas, Offset(rect.left + (rect.width - painter.width) / 2, rect.top + top * unit + shrunk / 2));
  }

  const ink = DmColors.light;
  text('DM FLEET & PARKING', 4, 2.6, FontWeight.w800, ink.primary);

  final qr = QrImage(QrCode.fromData(data: label.qrToken, errorCorrectLevel: QrErrorCorrectLevel.M));
  final qrSize = 40 * unit;
  final module = qrSize / qr.moduleCount;
  final origin = Offset(rect.left + (rect.width - qrSize) / 2, rect.top + 9 * unit);
  final dark = Paint()..color = Colors.black;
  for (var y = 0; y < qr.moduleCount; y++) {
    for (var x = 0; x < qr.moduleCount; x++) {
      if (qr.isDark(y, x)) {
        // A hair wider than the module so neighbouring squares never show a seam.
        canvas.drawRect(Rect.fromLTWH(origin.dx + x * module, origin.dy + y * module, module + .5, module + .5), dark);
      }
    }
  }

  text(label.registrationNumber, 52, 6, FontWeight.w800, ink.text);
  text('${label.category} · ${label.type}', 61, 3, FontWeight.w600, ink.text2, minSizeMm: 2);
}

Future<Uint8List> _toPng(int width, int height, void Function(Canvas canvas) paint) async {
  final recorder = ui.PictureRecorder();
  paint(Canvas(recorder));
  final picture = recorder.endRecording();
  final image = await picture.toImage(width, height);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  picture.dispose();
  return data!.buffer.asUint8List();
}

/// One label as a PNG at 300 dpi (591 × 827 px).
Future<Uint8List> renderLabelPng(QrLabel label) {
  const dpmm = 300 / 25.4;
  final w = (_labelWmm * dpmm).round();
  final h = (_labelHmm * dpmm).round();
  return _toPng(w, h, (canvas) => paintLabel(canvas, Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()), label));
}

/// The label centred near the top of an A4 page, as a PNG at 200 dpi, for printing.
Future<Uint8List> _renderPrintPagePng(QrLabel label) {
  const dpmm = 200 / 25.4;
  final w = (_a4Wmm * dpmm).round();
  final h = (_a4Hmm * dpmm).round();
  const left = (_a4Wmm - _labelWmm) / 2;
  const top = 20.0;
  return _toPng(w, h, (canvas) {
    canvas.drawRect(Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()), Paint()..color = Colors.white);
    paintLabel(canvas, const Rect.fromLTWH(left * dpmm, top * dpmm, _labelWmm * dpmm, _labelHmm * dpmm), label);
  });
}

String _fileSafe(String value) => value.replaceAll(RegExp('[^A-Za-z0-9-]+'), '_');

/// A-12: one vehicle's label: preview, then Print, Share image, Save image.
class QrLabelScreen extends ConsumerStatefulWidget {
  const QrLabelScreen({super.key, required this.vehicleId});

  final int vehicleId;

  @override
  ConsumerState<QrLabelScreen> createState() => _QrLabelScreenState();
}

class _QrLabelScreenState extends ConsumerState<QrLabelScreen> {
  late Future<QrLabel> _label = _load();

  Future<QrLabel> _load() async => (await ref.read(adminReposProvider).qrLabels([widget.vehicleId])).single;

  Future<void> _print(QrLabel label) async {
    try {
      final page = await _renderPrintPagePng(label);
      await Printing.layoutPdf(
        name: 'QR label ${label.registrationNumber}',
        format: PdfPageFormat.a4,
        onLayout: (_) async {
          final doc = pw.Document(title: 'DM QR label')
            ..addPage(
              pw.Page(
                pageFormat: PdfPageFormat.a4,
                margin: pw.EdgeInsets.zero,
                build: (_) => pw.Image(pw.MemoryImage(page), fit: pw.BoxFit.fill),
              ),
            );
          return doc.save();
        },
      );
    } on Object catch (error, stackTrace) {
      ErrorReporting.reportCaught(error, stackTrace, action: 'print QR label');
      if (mounted) {
        showMessage(context, 'Printing failed: $error');
      }
    }
  }

  Future<void> _share(QrLabel label) async {
    try {
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/DM-label-${_fileSafe(label.registrationNumber)}.png');
      await file.writeAsBytes(await renderLabelPng(label), flush: true);
      await Share.shareXFiles([XFile(file.path, mimeType: 'image/png')], subject: 'QR label ${label.registrationNumber}');
    } on Object catch (error, stackTrace) {
      ErrorReporting.reportCaught(error, stackTrace, action: 'share QR label');
      if (mounted) {
        showMessage(context, 'Sharing failed: $error');
      }
    }
  }

  Future<void> _save(QrLabel label) async {
    try {
      if (!await Gal.hasAccess() && !await Gal.requestAccess()) {
        if (mounted) {
          showMessage(context, 'Allow access to photos to save labels.');
        }
        return;
      }
      await Gal.putImageBytes(await renderLabelPng(label), name: 'DM-label-${_fileSafe(label.registrationNumber)}');
      if (mounted) {
        showMessage(context, 'Saved to your photos.');
      }
    } on GalException catch (error, stackTrace) {
      ErrorReporting.reportCaught(error, stackTrace, action: 'save QR label');
      if (mounted) {
        showMessage(context, 'Saving failed: ${error.type.message}');
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('QR label')),
    body: FutureBuilder<QrLabel>(
      future: _label,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return ErrorView(error: snapshot.error!, onRetry: () => setState(() => _label = _load()));
        }
        if (!snapshot.hasData) {
          return const SkeletonList(count: 1, height: 360);
        }
        final label = snapshot.data!;
        return Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(DmSize.gutter),
                children: [
                  Center(
                    child: Container(
                      decoration: BoxDecoration(boxShadow: context.dm.cardShadow),
                      child: SizedBox(
                        width: 220,
                        child: AspectRatio(
                          aspectRatio: _labelWmm / _labelHmm,
                          child: CustomPaint(painter: _LabelPainter(label)),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Label 50 × 70 mm. Print prints it on an A4 sheet; Share and Save give a 300 dpi image.',
                    style: context.text.bodySmall,
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(DmSize.gutter, 8, DmSize.gutter, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    BusyButton(label: 'Print', icon: Icons.print_rounded, onPressed: () => _print(label)),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: BusyButton(
                            label: 'Share image',
                            icon: Icons.share_rounded,
                            outlined: true,
                            onPressed: () => _share(label),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: BusyButton(
                            label: 'Save image',
                            icon: Icons.download_rounded,
                            outlined: true,
                            onPressed: () => _save(label),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    ),
  );
}

class _LabelPainter extends CustomPainter {
  const _LabelPainter(this.label);

  final QrLabel label;

  @override
  void paint(Canvas canvas, Size size) => paintLabel(canvas, Offset.zero & size, label);

  @override
  bool shouldRepaint(_LabelPainter old) => old.label.qrToken != label.qrToken;
}
