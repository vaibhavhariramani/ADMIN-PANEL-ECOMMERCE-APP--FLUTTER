import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';

/// An image the admin picked in the browser, held in memory until upload.
class PickedImage {
  PickedImage(this.bytes, this.name, this.mimeType);
  final Uint8List bytes;
  final String name;
  final String mimeType;
}

final _picker = ImagePicker();

Future<PickedImage?> pickImage() async {
  final file = await _picker.pickImage(
    source: ImageSource.gallery,
    imageQuality: 70,
    maxWidth: 1600,
  );
  if (file == null) return null;
  return PickedImage(
    await file.readAsBytes(),
    file.name,
    file.mimeType ?? 'image/jpeg',
  );
}

/// Uploads [image] to the project's default Storage bucket under [folder]
/// and returns its download URL.
Future<String> uploadImage(PickedImage image, String folder) async {
  final ext = image.mimeType.split('/').last.replaceAll('jpeg', 'jpg');
  final path = '$folder/${DateTime.now().millisecondsSinceEpoch}.$ext';
  final ref = FirebaseStorage.instance.ref(path);
  await ref.putData(image.bytes, SettableMetadata(contentType: image.mimeType));
  return ref.getDownloadURL();
}
