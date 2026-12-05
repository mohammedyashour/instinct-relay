import 'dart:convert';
import 'dart:io';

import 'package:shared_preferences/shared_preferences.dart';

class GeneratedImage {
  GeneratedImage({required this.path, required this.prompt, required this.time});
  final String path;
  final String prompt;
  final int time;

  Map<String, Object> toJson() => {'path': path, 'prompt': prompt, 't': time};
}

/// Local list of images the user generated (paths returned by native).
class ImageHistory {
  ImageHistory._();
  static const _key = 'image_history';
  static const maxItems = 60;

  static Future<List<GeneratedImage>> load() async {
    try {
      final raw = (await SharedPreferences.getInstance()).getStringList(_key) ?? const [];
      final out = <GeneratedImage>[];
      for (final s in raw) {
        final m = jsonDecode(s) as Map;
        final path = m['path'].toString();
        if (!File(path).existsSync()) continue;
        out.add(GeneratedImage(
          path: path,
          prompt: m['prompt'].toString(),
          time: (m['t'] as num).toInt(),
        ));
      }
      return out;
    } catch (_) {
      return [];
    }
  }

  static Future<void> save(List<GeneratedImage> items) async {
    try {
      final trimmed = items.take(maxItems).map((e) => jsonEncode(e.toJson())).toList();
      await (await SharedPreferences.getInstance()).setStringList(_key, trimmed);
    } catch (_) {}
  }
}
