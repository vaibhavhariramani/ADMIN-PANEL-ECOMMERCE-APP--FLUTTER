import 'package:dotted_border/dotted_border.dart';
import 'package:flutter/material.dart';

import '../data/models.dart';
import '../services/image_upload.dart';

/// Coloured banner shown at the top of each section.
class PageHeader extends StatelessWidget {
  const PageHeader(this.title, {super.key, this.actions = const []});
  final String title;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: Theme.of(
                context,
              ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
            ),
          ),
          ...actions,
        ],
      ),
    );
  }
}

/// Network image that tolerates missing URLs and Storage CORS on the web.
class NetImage extends StatelessWidget {
  const NetImage(
    this.url, {
    super.key,
    this.fit = BoxFit.cover,
    this.width,
    this.height,
  });
  final String? url;
  final BoxFit fit;
  final double? width;
  final double? height;

  @override
  Widget build(BuildContext context) {
    final placeholder = Container(
      width: width,
      height: height,
      color: Colors.grey.shade200,
      alignment: Alignment.center,
      child: Icon(Icons.image_outlined, color: Colors.grey.shade500),
    );
    if (url == null || url!.isEmpty) return placeholder;
    return Image.network(
      url!,
      width: width,
      height: height,
      fit: fit,
      webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
      errorBuilder: (_, _, _) => placeholder,
    );
  }
}

class Avatar extends StatelessWidget {
  const Avatar(this.url, {super.key, this.icon = Icons.person, this.size = 40});
  final String url;
  final IconData icon;
  final double size;

  @override
  Widget build(BuildContext context) {
    return ClipOval(
      child: SizedBox(
        width: size,
        height: size,
        child: url.isEmpty
            ? Container(
                color: Theme.of(context).colorScheme.primaryContainer,
                child: Icon(icon, size: size * 0.6),
              )
            : NetImage(url),
      ),
    );
  }
}

/// Labelled text input used across the forms.
class LabeledField extends StatelessWidget {
  const LabeledField(
    this.label,
    this.controller, {
    super.key,
    this.hint,
    this.number = false,
    this.maxLines = 1,
    this.validator,
  });
  final String label;
  final TextEditingController controller;
  final String? hint;
  final bool number;
  final int maxLines;
  final String? Function(String?)? validator;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(8),
      child: TextFormField(
        controller: controller,
        maxLines: maxLines,
        keyboardType: number
            ? const TextInputType.numberWithOptions(decimal: true)
            : TextInputType.text,
        validator: validator,
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          border: const OutlineInputBorder(),
        ),
      ),
    );
  }
}

String? requiredField(String? v) =>
    v == null || v.trim().isEmpty ? 'Required' : null;

String? numberField(String? v) {
  if (v == null || v.trim().isEmpty) return 'Required';
  return num.tryParse(v.trim()) == null ? 'Enter a number' : null;
}

/// Dotted drop zone that shows a picked image or an existing URL.
class ImagePickBox extends StatelessWidget {
  const ImagePickBox({
    super.key,
    required this.onPick,
    this.image,
    this.url,
    this.height = 160,
    this.label = 'Add image',
  });
  final PickedImage? image;
  final String? url;
  final VoidCallback onPick;
  final double height;
  final String label;

  @override
  Widget build(BuildContext context) {
    Widget child;
    if (image != null) {
      child = Image.memory(image!.bytes, fit: BoxFit.cover);
    } else if (url != null && url!.isNotEmpty) {
      child = NetImage(url);
    } else {
      child = Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.add_a_photo_outlined),
          const SizedBox(height: 4),
          Text(label),
        ],
      );
    }
    return InkWell(
      onTap: onPick,
      child: DottedBorder(
        options: const RoundedRectDottedBorderOptions(
          radius: Radius.circular(8),
          color: Colors.black45,
        ),
        child: SizedBox(
          height: height,
          width: double.infinity,
          child: Center(child: child),
        ),
      ),
    );
  }
}

/// Coloured pill for an order status.
class StatusChip extends StatelessWidget {
  const StatusChip(this.status, {super.key});
  final String status;

  static Color colorFor(String status) {
    switch (status) {
      case OrderStatus.completed:
        return Colors.green;
      case OrderStatus.placed:
        return Colors.blue;
      case OrderStatus.accepted:
        return Colors.orange;
      case OrderStatus.pickedUp:
        return Colors.deepPurple;
      default:
        return Colors.red;
    }
  }

  @override
  Widget build(BuildContext context) {
    final color = colorFor(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        status.isEmpty ? 'Unknown' : status,
        style: TextStyle(color: color, fontWeight: FontWeight.bold),
      ),
    );
  }
}

class SearchBox extends StatelessWidget {
  const SearchBox({super.key, required this.hint, required this.onChanged});
  final String hint;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 260,
      child: TextField(
        onChanged: onChanged,
        decoration: InputDecoration(
          isDense: true,
          hintText: hint,
          prefixIcon: const Icon(Icons.search),
          border: const OutlineInputBorder(
            borderRadius: BorderRadius.all(Radius.circular(24)),
          ),
        ),
      ),
    );
  }
}

/// Shows a spinner over the page while [task] runs, then a snackbar with the
/// result. Returns true when the task succeeded.
Future<bool> runWithProgress(
  BuildContext context,
  Future<void> Function() task, {
  String? success,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  final navigator = Navigator.of(context, rootNavigator: true);
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => const Center(child: CircularProgressIndicator()),
  );
  try {
    await task();
    navigator.pop();
    if (success != null) {
      messenger.showSnackBar(SnackBar(content: Text(success)));
    }
    return true;
  } catch (e) {
    navigator.pop();
    messenger.showSnackBar(
      SnackBar(
        backgroundColor: Colors.red.shade700,
        content: Text('Failed: $e'),
      ),
    );
    return false;
  }
}

Future<bool> confirm(BuildContext context, String message) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: Colors.red),
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Delete'),
        ),
      ],
    ),
  );
  return ok ?? false;
}

/// Wraps a stream builder with loading and error states.
class StreamView<T> extends StatelessWidget {
  const StreamView({super.key, required this.stream, required this.builder});
  final Stream<T> stream;
  final Widget Function(BuildContext, T) builder;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<T>(
      stream: stream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              'Could not load data: ${snapshot.error}',
              style: const TextStyle(color: Colors.red),
            ),
          );
        }
        if (!snapshot.hasData) {
          return const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        return builder(context, snapshot.data as T);
      },
    );
  }
}

/// Simple data table source over an in-memory list.
class ListTableSource<T> extends DataTableSource {
  ListTableSource(this.rows, this.cells, {this.onTap});
  final List<T> rows;
  final List<DataCell> Function(T) cells;
  final void Function(T)? onTap;

  @override
  DataRow? getRow(int index) {
    if (index >= rows.length) return null;
    final row = rows[index];
    return DataRow.byIndex(
      index: index,
      onSelectChanged: onTap == null ? null : (_) => onTap!(row),
      cells: cells(row),
    );
  }

  @override
  int get rowCount => rows.length;
  @override
  bool get isRowCountApproximate => false;
  @override
  int get selectedRowCount => 0;
}

int rowsPerPage(int count, [int max = 10]) =>
    count == 0 ? 1 : (count < max ? count : max);
