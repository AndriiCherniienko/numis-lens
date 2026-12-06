import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

class ImageStore {
  Future<String> persist(XFile file, String side) async {
    final folder = await directory();
    final extension =
        p.extension(file.path).isEmpty ? '.jpg' : p.extension(file.path);
    final name = '${DateTime.now().microsecondsSinceEpoch}_$side$extension';
    final destination = p.join(folder.path, name);
    await File(file.path).copy(destination);
    return destination;
  }

  Future<Directory> directory() async {
    final docs = await getApplicationDocumentsDirectory();
    final folder = Directory(p.join(docs.path, 'coin_images'));
    if (!await folder.exists()) {
      await folder.create(recursive: true);
    }
    return folder;
  }

  Future<String> writeBytes(String fileName, List<int> bytes) async {
    final safeName = p.basename(fileName);
    if (safeName.isEmpty || safeName == '.' || safeName == '..') {
      throw ArgumentError('Небезпечна назва файлу');
    }
    final folder = await directory();
    final destination = File(p.join(folder.path, safeName));
    await destination.writeAsBytes(bytes, flush: true);
    return destination.path;
  }
}
