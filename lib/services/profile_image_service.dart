import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

class ProfileImageService {
  Future<String?> pickAndSaveProfileImage() async {
    XFile? image;

    try {
      image = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
      );
    } on PlatformException {
      image = null;
    } catch (_) {
      image = null;
    }

    if (image != null) {
      return _copyToAppFolder(File(image.path));
    }

    final FilePickerResult? pickedFile;
    try {
      pickedFile = await FilePicker.platform.pickFiles(
        type: FileType.image,
        withData: false,
      );
    } catch (_) {
      return null;
    }
    final path = pickedFile?.files.single.path;
    if (path == null || path.isEmpty) return null;

    return _copyToAppFolder(File(path));
  }

  Future<String> _copyToAppFolder(File source) async {
    final directory = await getApplicationDocumentsDirectory();
    final extension = source.path.split('.').last;
    final fileName =
        'profile_${DateTime.now().millisecondsSinceEpoch}.$extension';
    final savedFile = File('${directory.path}/$fileName');

    await savedFile.writeAsBytes(await source.readAsBytes());
    return savedFile.path;
  }
}
