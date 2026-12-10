import 'dart:convert';

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';

import '../core/date_formats.dart';
import '../models/note_line.dart';
import '../models/note_session.dart';

class ExportService {
  String composeText(NoteSession session) {
    final StringBuffer buffer = StringBuffer();
    buffer.writeln(session.subject.toUpperCase());
    buffer.writeln(session.title);
    buffer.writeln(AppDateFormats.full(session.createdAt));
    if (session.duration > Duration.zero) {
      buffer.writeln('Duration: ${AppDateFormats.duration(session.duration)}');
    }
    buffer.writeln(List<String>.filled(32, '—').join());
    for (final NoteLine line in session.lines) {
      if (line.text.isEmpty) {
        buffer.writeln();
        continue;
      }
      if (line.isReview) {
        buffer.write('[Review] ');
      }
      buffer.writeln(line.text);
    }
    return buffer.toString().trimRight();
  }

  Future<void> copyToClipboard(NoteSession session) async {
    await Clipboard.setData(ClipboardData(text: composeText(session)));
  }

  Future<void> shareTxt(BuildContext context, NoteSession session) async {
    final String text = composeText(session);
    final List<int> bytes = utf8.encode(text);
    final String filename = _baseName(session, 'txt');
    await SharePlus.instance.share(
      ShareParams(
        files: <XFile>[
          XFile.fromData(
            Uint8List.fromList(bytes),
            mimeType: 'text/plain',
          ),
        ],
        fileNameOverrides: <String>[filename],
        subject: session.title,
        title: 'Share ${session.title}',
        sharePositionOrigin: _shareOrigin(context),
      ),
    );
  }

  Future<void> sharePdf(BuildContext context, NoteSession session) async {
    final Rect? origin = _shareOrigin(context);
    final Uint8List bytes = await buildPdf(session);
    final String filename = _baseName(session, 'pdf');
    await Printing.sharePdf(
      bytes: bytes,
      filename: filename,
      bounds: origin,
      subject: session.title,
      body: '${session.subject} • ${AppDateFormats.full(session.createdAt)}',
    );
  }

  Future<Uint8List> buildPdf(NoteSession session) async {
    final pw.Document document = pw.Document(
      title: session.title,
      subject: session.subject,
      author: 'Dictation Notes',
    );

    final pw.TextStyle bodyStyle = pw.TextStyle(
      fontSize: 12,
      lineSpacing: 3,
      color: PdfColors.grey900,
    );
    final pw.TextStyle reviewStyle = pw.TextStyle(
      fontSize: 12,
      lineSpacing: 3,
      color: PdfColors.orange900,
    );

    document.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(42, 42, 42, 48),
        footer: (pw.Context context) {
          return pw.Align(
            alignment: pw.Alignment.centerRight,
            child: pw.Text(
              'Page ${context.pageNumber} of ${context.pagesCount}',
              style: const pw.TextStyle(
                fontSize: 9,
                color: PdfColors.grey600,
              ),
            ),
          );
        },
        build: (pw.Context context) {
          final List<pw.Widget> widgets = <pw.Widget>[
            pw.Text(
              session.subject.toUpperCase(),
              style: pw.TextStyle(
                fontSize: 10,
                letterSpacing: 1.4,
                color: PdfColors.teal700,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
            pw.SizedBox(height: 4),
            pw.Text(
              _pdfSafe(session.title),
              style: pw.TextStyle(
                fontSize: 22,
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.grey900,
              ),
            ),
            pw.SizedBox(height: 5),
            pw.Text(
              _pdfSafe(AppDateFormats.full(session.createdAt)),
              style: const pw.TextStyle(
                fontSize: 10,
                color: PdfColors.grey600,
              ),
            ),
            if (session.duration > Duration.zero)
              pw.Text(
                'Duration: ${AppDateFormats.duration(session.duration)}',
                style: const pw.TextStyle(
                  fontSize: 10,
                  color: PdfColors.grey600,
                ),
              ),
            pw.Divider(height: 22, color: PdfColors.grey400),
          ];

          for (final NoteLine line in session.lines) {
            if (line.text.isEmpty) {
              widgets.add(pw.SizedBox(height: 8));
              continue;
            }
            widgets.add(
              pw.Padding(
                padding: const pw.EdgeInsets.only(bottom: 3),
                child: pw.Row(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: <pw.Widget>[
                    if (line.isReview)
                      pw.Container(
                        margin: const pw.EdgeInsets.only(right: 6, top: 2),
                        padding: const pw.EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 1,
                        ),
                        decoration: pw.BoxDecoration(
                          color: PdfColors.orange100,
                          borderRadius: pw.BorderRadius.circular(3),
                        ),
                        child: pw.Text(
                          'Review',
                          style: const pw.TextStyle(
                            fontSize: 7,
                            color: PdfColors.orange900,
                          ),
                        ),
                      ),
                    pw.Expanded(
                      child: pw.Text(
                        _pdfSafe(line.text),
                        style: line.isReview ? reviewStyle : bodyStyle,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }

          if (session.lines.every((NoteLine line) => line.text.isEmpty)) {
            widgets.add(
              pw.Text(
                'This session has no transcript yet.',
                style: const pw.TextStyle(
                  fontSize: 12,
                  color: PdfColors.grey600,
                ),
              ),
            );
          }

          return widgets;
        },
      ),
    );

    return document.save();
  }

  String _baseName(NoteSession session, String extension) {
    final String stamp = DateFormat('yyyyMMdd_HHmm').format(
      session.createdAt.toLocal(),
    );
    final String subject = AppDateFormats.safeFileSegment(session.subject);
    final String title = AppDateFormats.safeFileSegment(session.title);
    return '${subject}_${title}_$stamp.$extension';
  }

  Rect? _shareOrigin(BuildContext context) {
    final RenderObject? renderObject = context.findRenderObject();
    if (renderObject is RenderBox && renderObject.hasSize) {
      return renderObject.localToGlobal(Offset.zero) & renderObject.size;
    }
    return null;
  }

  String _pdfSafe(String value) {
    return value
        .replaceAll('“', '"')
        .replaceAll('”', '"')
        .replaceAll('‘', "'")
        .replaceAll('’', "'")
        .replaceAll('–', '-')
        .replaceAll('—', '-')
        .replaceAll('…', '...');
  }
}
