// ignore_for_file: prefer_const_constructors, prefer_const_literals_to_create_immutables
import 'package:material_ui/material_ui.dart';
import '../network/api.dart';
import '../network/media.dart';
import '../ui/ui.dart';

/// A row of pictures to scroll through. Tap one to see it large.
class PictureStrip extends StatelessWidget {
  const PictureStrip({super.key, required this.urls, this.height = 200});
  final List<String> urls;
  final double height;

  Widget picture(String url, BoxFit fit) => Image.network(url,
      fit: fit,
      errorBuilder: (context, error, stack) =>
          Center(child: Icon(Icons.broken_image_outlined, color: inkMuted)));

  @override
  Widget build(BuildContext context) {
    if (urls.isEmpty) return const SizedBox.shrink();
    return SizedBox(
      height: height,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: urls.length,
        separatorBuilder: (context, i) => const SizedBox(width: 8),
        itemBuilder: (context, i) => GestureDetector(
          onTap: () => showDialog<void>(
            context: context,
            builder: (c) => Dialog(
              child: InteractiveViewer(child: picture(urls[i], BoxFit.contain)),
            ),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: SizedBox(
                width: urls.length == 1 ? 320 : height * 1.3,
                child: picture(urls[i], BoxFit.cover)),
          ),
        ),
      ),
    );
  }
}

/// Lets the person add up to [most] pictures. Returns their ids, or null if they cancel.
Future<List<String>?> choosePictures(BuildContext context,
    {required String title, required int most}) {
  final ids = <String>[];
  var busy = false;
  return showDialog<List<String>>(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, setState) => AlertDialog(
        title: Text(title),
        content: SizedBox(
          width: 400,
          child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Up to $most pictures, each under 5 MB.',
                    style: TextStyle(color: inkMuted)),
                const SizedBox(height: 12),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (var i = 0; i < ids.length; i++)
                    Chip(
                        label: Text('Picture ${i + 1}'),
                        onDeleted: () => setState(() => ids.removeAt(i))),
                ]),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  icon: const Icon(Icons.add_photo_alternate_outlined),
                  label: Text(busy ? 'Uploading...' : 'Add a picture'),
                  onPressed: busy || ids.length >= most
                      ? null
                      : () async {
                          setState(() => busy = true);
                          try {
                            final id = await Media.pickAndUpload(context: context);
                            if (id != null) ids.add(id);
                          } catch (e) {
                            if (c.mounted) toast(c, Api.message(e));
                          }
                          if (c.mounted) setState(() => busy = false);
                        },
                ),
              ]),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
          FilledButton(
              onPressed: busy ? null : () => Navigator.pop(c, List.of(ids)),
              child: const Text('Done')),
        ],
      ),
    ),
  );
}
