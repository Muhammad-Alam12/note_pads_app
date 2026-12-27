import 'dart:io';

import 'package:google_mlkit_document_scanner/google_mlkit_document_scanner.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import '../store.dart';
import 'media_service.dart';
import 'ad_service.dart';

class ScanResult {
  ScanResult(this.images, this.text, this.pdfPath);
  final List<String> images;
  final String text;
  final String? pdfPath;
}

/// Camera document scanner (edge detection, crop, filters) + on-device OCR.
/// Everything runs offline on the phone.
class ScanService {
  static Future<ScanResult?> scan() async {
    AdService.skipNextResume();
    final scanner = DocumentScanner(
      options: DocumentScannerOptions(
        documentFormats: const {DocumentFormat.jpeg, DocumentFormat.pdf},
        pageLimit: 20,
        mode: ScannerMode.full,
        isGalleryImport: true,
      ),
    );
    try {
      final r = await scanner.scanDocument();
      final dir = await MediaService.mediaDir();
      final images = <String>[];
      for (final p in r.images ?? const <String>[]) {
        final src = File(p.replaceFirst('file://', ''));
        if (!await src.exists()) continue;
        final dest = '${dir.path}/${newId()}.jpg';
        await src.copy(dest);
        images.add(dest);
      }
      String? pdf;
      final pdfUri = r.pdf?.uri;
      if (pdfUri != null) {
        final src = File(pdfUri.replaceFirst('file://', ''));
        if (await src.exists()) {
          pdf = '${dir.path}/${newId()}.pdf';
          await src.copy(pdf);
        }
      }
      if (images.isEmpty && pdf == null) return null;
      final text = await recognize(images);
      return ScanResult(images, text, pdf);
    } catch (_) {
      return null;
    } finally {
      scanner.close();
    }
  }

  /// Reads the text in photos (Latin script: English, Roman Urdu, numbers).
  static Future<String> recognize(List<String> paths) async {
    final rec = TextRecognizer();
    final out = <String>[];
    try {
      for (final p in paths) {
        final t = await rec.processImage(InputImage.fromFilePath(p));
        if (t.text.trim().isNotEmpty) out.add(t.text.trim());
      }
    } catch (_) {
    } finally {
      rec.close();
    }
    return out.join('\n\n---\n\n');
  }
}
