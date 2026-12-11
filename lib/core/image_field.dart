import 'package:cached_network_image/cached_network_image.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'widgets.dart';

/// Asks camera or library (the browser has only its file picker).
Future<XFile?> pickImage(BuildContext context, {required double maxWidth}) async {
  final source = kIsWeb
      ? ImageSource.gallery
      : await showModalBottomSheet<ImageSource>(
          context: context,
          showDragHandle: true,
          builder: (sheet) => SafeArea(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              for (final (source, icon, label) in const [
                (ImageSource.camera, Icons.photo_camera_outlined, 'Take photo'),
                (ImageSource.gallery, Icons.photo_library_outlined, 'Choose from library'),
              ])
                ListTile(
                  leading: Icon(icon),
                  title: Text(label),
                  onTap: () => Navigator.pop(sheet, source),
                ),
            ]),
          ),
        );
  if (source == null) return null;
  return ImagePicker().pickImage(source: source, maxWidth: maxWidth, imageQuality: 82);
}

/// Picks an image, uploads it under [folder] with a progress ring and reports
/// the download URL. Images are downscaled so the shop app loads them quickly.
class ImageField extends StatefulWidget {
  const ImageField({
    super.key,
    required this.label,
    required this.folder,
    required this.url,
    required this.onUploaded,
    this.height = 160,
  });

  final String label;
  final String folder;
  final String url;
  final ValueChanged<String> onUploaded;
  final double height;

  @override
  State<ImageField> createState() => _ImageFieldState();
}

class _ImageFieldState extends State<ImageField> {
  double? _progress;

  Future<void> _upload(XFile file) async {
    try {
      setState(() => _progress = 0);
      final bytes = await file.readAsBytes();
      final ref = FirebaseStorage.instance
          .ref('${widget.folder}/${DateTime.now().millisecondsSinceEpoch}_${file.name}');
      final task = ref.putData(
          bytes, SettableMetadata(contentType: file.mimeType ?? 'image/jpeg'));
      task.snapshotEvents.listen((s) {
        if (mounted && s.totalBytes > 0) {
          setState(() => _progress = s.bytesTransferred / s.totalBytes);
        }
      }, onError: (_) {});
      await task;
      final url = await ref.getDownloadURL();
      if (mounted) widget.onUploaded(url);
    } catch (e) {
      if (mounted) toast(context, 'Upload failed: ${errorText(e)}', error: true);
    } finally {
      if (mounted) setState(() => _progress = null);
    }
  }

  Future<void> _choose() async {
    final file = await pickImage(context, maxWidth: 1600);
    if (file != null && mounted) await _upload(file);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: _progress == null ? _choose : null,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        height: widget.height,
        width: double.infinity,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: scheme.outlineVariant),
        ),
        child: _progress != null
            ? Center(
                child: CircularProgressIndicator(value: _progress == 0 ? null : _progress))
            : widget.url.isNotEmpty
                ? CachedNetworkImage(imageUrl: widget.url, fit: BoxFit.contain)
                : Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    const Icon(Icons.add_photo_alternate_outlined, size: 32),
                    const SizedBox(height: 8),
                    Text(widget.label),
                  ]),
      ),
    );
  }
}
