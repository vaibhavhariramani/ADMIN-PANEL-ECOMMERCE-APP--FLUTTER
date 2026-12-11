import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../core/image_field.dart';
import '../core/widgets.dart';
import '../data/models.dart';
import '../data/repo.dart';

class BannersPage extends StatelessWidget {
  const BannersPage({super.key});

  @override
  Widget build(BuildContext context) => Live<List<Doc>>(
        stream: BannerRepo.watch,
        skeleton: const Skeleton(rows: 3, height: 150),
        builder: (context, docs) => PageBody(
          maxWidth: 760,
          child: ListView(padding: const EdgeInsets.all(16), children: [
            ImageField(
              label: 'Upload a new banner (wide image works best)',
              folder: 'Banner',
              url: '',
              onUploaded: (url) async {
                try {
                  await BannerRepo.add(url);
                  if (context.mounted) toast(context, 'Banner is live');
                } catch (e) {
                  if (context.mounted) toast(context, errorText(e), error: true);
                }
              },
            ),
            const SectionTitle('Showing in the shop app'),
            if (docs.isEmpty) const Text('No banners yet.'),
            for (final d in docs)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Card(
                  clipBehavior: Clip.antiAlias,
                  child: Stack(children: [
                    CachedNetworkImage(
                      imageUrl: '${d.data()!['image'] ?? ''}',
                      height: 170,
                      width: double.infinity,
                      fit: BoxFit.cover,
                      errorWidget: (_, __, ___) => const SizedBox(
                          height: 170, child: Icon(Icons.broken_image_outlined)),
                    ),
                    Positioned(
                      right: 8,
                      top: 8,
                      child: IconButton.filledTonal(
                        tooltip: 'Remove banner',
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () async {
                          if (!await confirm(context,
                              title: 'Remove banner?',
                              message: 'Customers will stop seeing it.',
                              action: 'Remove',
                              destructive: true)) {
                            return;
                          }
                          try {
                            await BannerRepo.delete(d.id);
                          } catch (e) {
                            if (context.mounted) {
                              toast(context, errorText(e), error: true);
                            }
                          }
                        },
                      ),
                    ),
                  ]),
                ),
              ),
          ]),
        ),
      );
}
