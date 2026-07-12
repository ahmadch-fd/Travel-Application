import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:tourism_app/data/models/booking_receipt.dart';

class ReceiptScreen extends StatefulWidget {
  const ReceiptScreen({super.key, required this.receipt});

  final BookingReceipt receipt;

  @override
  State<ReceiptScreen> createState() => _ReceiptScreenState();
}

class _ReceiptScreenState extends State<ReceiptScreen> {
  bool _isDownloading = false;
  String? _downloadPath;

  BookingReceipt get receipt => widget.receipt;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          'PDF Slip',
          style: GoogleFonts.playfairDisplay(
            color: colors.onSurface,
            fontSize: 25,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final contentWidth = constraints.maxWidth > 620
              ? 560.0
              : constraints.maxWidth - 36;

          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 120),
            child: Center(
              child: SizedBox(
                width: contentWidth,
                child: _ReceiptPreview(
                  receipt: receipt,
                  formatDate: _formatDate,
                ),
              ),
            ),
          );
        },
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 14),
          decoration: BoxDecoration(
            color: colors.surface,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.08),
                blurRadius: 18,
                offset: const Offset(0, -8),
              ),
            ],
          ),
          child: ElevatedButton.icon(
            onPressed: _isDownloading ? null : _downloadPdf,
            icon: _isDownloading
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      color: Colors.white,
                      strokeWidth: 2,
                    ),
                  )
                : const Icon(Icons.download_rounded, color: Colors.white),
            label: Text(
              _downloadPath == null ? 'Save / Share PDF' : 'Saved',
              style: GoogleFonts.poppins(
                color: Colors.white,
                fontWeight: FontWeight.w800,
              ),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF1877F2),
              minimumSize: const Size.fromHeight(56),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _downloadPdf() async {
    setState(() => _isDownloading = true);

    final bytes = await _buildPdf();
    final fileName = 'booking_slip_${receipt.bookingId}.pdf';
    final directory = await _downloadDirectory();
    final file = File('${directory.path}/$fileName');
    await file.writeAsBytes(bytes);

    await Printing.sharePdf(bytes: bytes, filename: fileName);

    if (!mounted) return;
    setState(() {
      _isDownloading = false;
      _downloadPath = file.path;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'PDF downloaded: ${file.path}',
          style: GoogleFonts.poppins(),
        ),
      ),
    );
  }

  Future<Uint8List> _buildPdf() async {
    final pdf = pw.Document();
    pdf.addPage(
      pw.Page(
        build: (context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                'Tourism App Booking Slip',
                style: pw.TextStyle(
                  fontSize: 24,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.SizedBox(height: 16),
              pw.Text('Booking ID: ${receipt.bookingId}'),
              pw.Text('Destination: ${receipt.destinationName}'),
              pw.Text('Location: ${receipt.location}'),
              pw.Text(
                'Dates: ${_formatDate(receipt.startDate)} - ${_formatDate(receipt.endDate)}',
              ),
              pw.Text('Trip Days: ${receipt.days}'),
              pw.SizedBox(height: 14),
              for (final line in receipt.lines)
                pw.Text('${line.label}: \$${line.price}'),
              pw.Divider(),
              pw.Text(
                'Total Paid: \$${receipt.total}',
                style: pw.TextStyle(
                  fontSize: 18,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.SizedBox(height: 16),
              pw.Text('Payment Status: Confirmed test payment'),
            ],
          );
        },
      ),
    );

    return pdf.save();
  }

  Future<Directory> _downloadDirectory() async {
    if (Platform.isAndroid) {
      final publicDownloads = Directory('/storage/emulated/0/Download');
      try {
        if (!await publicDownloads.exists()) {
          await publicDownloads.create(recursive: true);
        }

        return publicDownloads;
      } catch (_) {
        // Scoped storage may block direct writes to public Downloads.
      }
    }

    try {
      final downloads = await getDownloadsDirectory();
      if (downloads != null) return downloads;
    } catch (_) {
      // Some mobile platforms do not expose a public downloads directory.
    }

    if (Platform.isAndroid) {
      final external = await getExternalStorageDirectory();
      if (external != null) return external;
    }

    return getApplicationDocumentsDirectory();
  }

  String _formatDate(DateTime date) {
    const months = [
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

    return '${date.day} ${months[date.month - 1]} ${date.year}';
  }
}

class _ReceiptPreview extends StatelessWidget {
  const _ReceiptPreview({required this.receipt, required this.formatDate});

  final BookingReceipt receipt;
  final String Function(DateTime date) formatDate;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Tourism App Booking Slip',
            style: GoogleFonts.playfairDisplay(
              color: colors.onSurface,
              fontSize: 27,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 16),
          _PreviewRow(label: 'Booking ID', value: receipt.bookingId),
          _PreviewRow(label: 'Destination', value: receipt.destinationName),
          _PreviewRow(label: 'Location', value: receipt.location),
          _PreviewRow(
            label: 'Dates',
            value:
                '${formatDate(receipt.startDate)} - ${formatDate(receipt.endDate)}',
          ),
          _PreviewRow(label: 'Trip Days', value: '${receipt.days}'),
          const Divider(height: 28),
          for (final line in receipt.lines)
            _PreviewRow(label: line.label, value: '\$${line.price}'),
          const Divider(height: 28),
          Row(
            children: [
              Text(
                'Total Paid',
                style: GoogleFonts.poppins(
                  color: colors.onSurface,
                  fontSize: 17,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const Spacer(),
              Text(
                '\$${receipt.total}',
                style: GoogleFonts.poppins(
                  color: const Color(0xFF1877F2),
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Payment Status: Confirmed test payment',
            style: GoogleFonts.poppins(
              color: const Color(0xFF10B981),
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _PreviewRow extends StatelessWidget {
  const _PreviewRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 2,
            child: Text(
              label,
              style: GoogleFonts.poppins(
                color: colors.onSurface.withValues(alpha: 0.62),
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 3,
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: GoogleFonts.poppins(
                color: colors.onSurface,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
