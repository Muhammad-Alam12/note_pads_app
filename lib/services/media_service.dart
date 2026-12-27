import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

import '../store.dart';
import 'ad_service.dart';

/// Copies picked photos into the app's own folder so they survive.
class MediaService {
  static final _picker = ImagePicker();

  static Future<Directory> mediaDir() async {
    final d = await getApplicationDocumentsDirectory();
    final m = Directory('${d.path}/media');
    if (!await m.exists()) await m.create(recursive: true);
    return m;
  }

  static Future<String?> pickImage({required bool camera}) async {
    AdService.skipNextResume();
    final x = await _picker.pickImage(
      source: camera ? ImageSource.camera : ImageSource.gallery,
      imageQuality: 85,
      maxWidth: 2000,
    );
    if (x == null) return null;
    final dir = await mediaDir();
    final ext = x.path.contains('.') ? x.path.split('.').last : 'jpg';
    final dest = '${dir.path}/${newId()}.$ext';
    await File(x.path).copy(dest);
    return dest;
  }

  static Future<String> newAudioPath() async {
    final dir = await mediaDir();
    return '${dir.path}/${newId()}.m4a';
  }
}
