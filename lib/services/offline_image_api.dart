import 'package:flutter/services.dart';

/// One downloadable offline image model (SDXL-Lightning int8, RealVisXL, LCM).
/// Field names mirror the native ImageOffline.list map.
class OfflineImageModel {
  OfflineImageModel({
    required this.id,
    required this.title,
    required this.desc,
    required this.license,
    required this.licenseUrl,
    required this.source,
    required this.sizeMb,
    required this.installed,
    required this.downloading,
    required this.progress,
    required this.note,
    required this.minRamMb,
    required this.deviceRamMb,
    required this.availRamMb,
    required this.ramOk,
    required this.sizes,
    required this.defSize,
    required this.steps,
    required this.defSteps,
  });

  final String id;
  final String title;
  final String desc;
  final String license;
  final String licenseUrl;
  final String source;
  final int sizeMb;
  final bool installed;
  final bool downloading;
  final int progress; // 0..100
  final String note; // download error/note, empty when installed
  final int minRamMb;
  final int deviceRamMb;
  final int availRamMb; // live free RAM at query time
  final bool ramOk;
  final List<int> sizes;
  final int defSize;
  final List<int> steps;
  final int defSteps;

  static OfflineImageModel fromMap(Map m) => OfflineImageModel(
        id: m['id'].toString(),
        title: m['title'].toString(),
        desc: m['desc'].toString(),
        license: m['license'].toString(),
        licenseUrl: m['licenseUrl'].toString(),
        source: m['source'].toString(),
        sizeMb: (m['sizeMb'] as num? ?? 0).toInt(),
        installed: m['installed'] == true,
        downloading: m['downloading'] == true,
        progress: (m['progress'] as num? ?? 0).toInt(),
        note: (m['note'] ?? '').toString(),
        minRamMb: (m['minRamMb'] as num? ?? 0).toInt(),
        deviceRamMb: (m['deviceRamMb'] as num? ?? 0).toInt(),
        availRamMb: (m['availRamMb'] as num? ?? 0).toInt(),
        ramOk: m['ramOk'] == true,
        sizes: [for (final v in (m['sizes'] as List? ?? const [])) (v as num).toInt()],
        defSize: (m['defSize'] as num? ?? 0).toInt(),
        steps: [for (final v in (m['steps'] as List? ?? const [])) (v as num).toInt()],
        defSteps: (m['defSteps'] as num? ?? 0).toInt(),
      );
}

/// Live state of the background generation process (native :img process).
class OfflineImageStatus {
  OfflineImageStatus({
    required this.state,
    required this.phase,
    required this.step,
    required this.steps,
    required this.path,
    required this.elapsedMs,
    required this.msPerStep,
    required this.rssMb,
    required this.peakRssMb,
    required this.availRamMb,
    required this.model,
    required this.log,
    required this.error,
  });

  /// idle | loading | running | done | error | canceled
  final String state;
  final String phase;
  final int step;
  final int steps;
  final String path; // output png when state == done
  final int elapsedMs;
  final int msPerStep;
  final int rssMb;
  final int peakRssMb;
  final int availRamMb; // live free RAM at query time
  final String model;
  final String log;
  final String error;

  bool get busy => state == 'loading' || state == 'running';

  static OfflineImageStatus fromMap(Map m) => OfflineImageStatus(
        state: (m['state'] ?? 'idle').toString(),
        phase: (m['phase'] ?? '').toString(),
        step: (m['step'] as num? ?? 0).toInt(),
        steps: (m['steps'] as num? ?? 0).toInt(),
        path: (m['path'] ?? '').toString(),
        elapsedMs: (m['elapsedMs'] as num? ?? 0).toInt(),
        msPerStep: (m['msPerStep'] as num? ?? 0).toInt(),
        rssMb: (m['rssMb'] as num? ?? 0).toInt(),
        peakRssMb: (m['peakRssMb'] as num? ?? 0).toInt(),
        availRamMb: (m['availRamMb'] as num? ?? 0).toInt(),
        model: (m['model'] ?? '').toString(),
        log: (m['log'] ?? '').toString(),
        error: (m['error'] ?? '').toString(),
      );
}

/// Thin wrapper over the native offline image engine bridge.
/// Never touches relay_api.dart; own channel constant, same channel name.
class OfflineImageApi {
  OfflineImageApi._();
  static const _channel = MethodChannel('com.instinct.relay/app');

  static Future<List<OfflineImageModel>> models() async {
    final r = await _channel.invokeMethod('imageOfflineModels');
    return [for (final m in (r as List? ?? const [])) OfflineImageModel.fromMap(m as Map)];
  }

  /// Starts (or resumes) the download. The UI must show the licence dialog
  /// first and pass accepted: true only after the user agrees.
  /// Returns {ok: true} or {ok: false, error: <arabic message>}.
  static Future<Map<String, Object?>> download(String id, {required bool accepted}) async {
    final r = await _channel.invokeMethod('imageOfflineDownload', {'id': id, 'accepted': accepted});
    return Map<String, Object?>.from(r as Map? ?? const {'ok': false});
  }

  static Future<void> pause(String id) => _channel.invokeMethod('imageOfflinePause', {'id': id});

  static Future<void> delete(String id) => _channel.invokeMethod('imageOfflineDelete', {'id': id});

  /// Queues a generation in the native :img process.
  /// size/steps 0 = model default; seed 0 = random.
  /// Returns {ok: true} or {ok: false, error: <arabic message>}.
  static Future<Map<String, Object?>> start(
    String id,
    String prompt, {
    int size = 0,
    int steps = 0,
    int seed = 0,
  }) async {
    final r = await _channel.invokeMethod('imageOfflineStart', {
      'id': id,
      'prompt': prompt,
      'size': size,
      'steps': steps,
      'seed': seed,
    });
    return Map<String, Object?>.from(r as Map? ?? const {'ok': false});
  }

  static Future<OfflineImageStatus> status() async {
    final r = await _channel.invokeMethod('imageOfflineStatus');
    return OfflineImageStatus.fromMap(r as Map? ?? const {});
  }

  static Future<void> cancel() => _channel.invokeMethod('imageOfflineCancel');
}
