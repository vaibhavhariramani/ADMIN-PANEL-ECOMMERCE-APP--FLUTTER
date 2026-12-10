import 'package:flutter/material.dart';

import '../data/data_provider.dart';
import '../data/models.dart';
import '../services/image_upload.dart';
import '../widgets/common.dart';

/// Home-screen slider banners shown in the customer app.
class BannersScreen extends StatelessWidget {
  const BannersScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        PageHeader(
          'Home slide banners',
          actions: [
            FilledButton.icon(
              onPressed: () => _add(context),
              icon: const Icon(Icons.add_photo_alternate_outlined),
              label: const Text('Add banner'),
            ),
          ],
        ),
        StreamView<List<Doc>>(
          stream: dataProvider.banners(),
          builder: (context, docs) {
            if (docs.isEmpty) {
              return const Card(
                child: Padding(
                  padding: EdgeInsets.all(32),
                  child: Center(child: Text('No banners yet.')),
                ),
              );
            }
            return GridView.extent(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              maxCrossAxisExtent: 420,
              childAspectRatio: 2,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              children: [
                for (final d in docs)
                  Card(
                    clipBehavior: Clip.antiAlias,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        NetImage(d.str('image')),
                        Align(
                          alignment: Alignment.topRight,
                          child: IconButton.filledTonal(
                            tooltip: 'Delete banner',
                            icon: const Icon(Icons.delete_outline),
                            onPressed: () => _delete(context, d),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }

  Future<void> _add(BuildContext context) async {
    final image = await pickImage();
    if (image == null || !context.mounted) return;
    await runWithProgress(context, () async {
      final url = await uploadImage(image, 'banners');
      await dataProvider.col(Collections.banners).add({
        'screen': 'slide',
        'image': url,
      });
    }, success: 'Banner added');
  }

  Future<void> _delete(BuildContext context, Doc d) async {
    if (!await confirm(context, 'Delete this banner?')) return;
    if (!context.mounted) return;
    await runWithProgress(
      context,
      () => d.reference.delete(),
      success: 'Banner deleted',
    );
  }
}
