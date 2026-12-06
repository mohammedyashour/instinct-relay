import 'game_coins.dart';
import 'game_points.dart';

/// Cloud-sync bridge for the unified points wallet (Firebase via Backend's
/// relay server).
///
/// The app holds no Firebase SDK: sync travels over the existing native
/// MethodChannel to the relay server, which owns the Firebase Admin service
/// account and writes one document per player (players/{accountId}/wallet).
///
/// Until Backend ships the channel endpoints, [configure] stays unwired and
/// the wallet works fully offline from local storage. Once they do, wire it
/// in one line:
///
/// ```dart
/// WalletSyncBridge.instance.configure(
///   push: (snapshot) => RelayApi.pointsWalletSync(snapshot),
/// );
/// ```
class WalletSyncBridge {
  WalletSyncBridge._();
  static final WalletSyncBridge instance = WalletSyncBridge._();

  /// Sends the wallet snapshot to the server and returns the authoritative
  /// merged snapshot, or null when offline / unsigned-in.
  Future<Map<String, int>?> Function(Map<String, int> snapshot)? _push;

  bool _wired = false;
  bool get isWired => _wired;

  /// Connects the wallet to the server sync endpoint.
  void configure({
    required Future<Map<String, int>?> Function(Map<String, int> snapshot) push,
  }) {
    _push = push;
    _wired = true;
    GamePoints.shared.onWalletChanged = _onLocalChange;
    GameCoins.shared.onWalletChanged = _onLocalChange;
  }

  Map<String, int> _snapshot() => <String, int>{
    'total': GamePoints.shared.total,
    'lifetime': GamePoints.shared.lifetime,
    'coinsEarned': GameCoins.shared.earned,
    'coinsSpent': GameCoins.shared.spent,
  };

  /// Adopts the server's merged wallet: points and, when present, coins.
  void _adopt(Map<String, int> merged) {
    GamePoints.shared.adoptMerged(merged);
    if (merged.containsKey('coinsEarned')) {
      GameCoins.shared.adoptMerged({
        'earned': merged['coinsEarned']!,
        'spent': merged['coinsSpent'] ?? GameCoins.shared.spent,
      });
    }
  }

  void _onLocalChange() {
    final push = _push;
    if (push == null) return;
    // Fire-and-forget: local storage is the source of truth; the server
    // max-merges each field, so retries and offline gaps resolve themselves
    // on the next push.
    push(_snapshot())
        .then((merged) {
          if (merged != null) _adopt(merged);
        })
        .catchError((_) {});
  }

  /// Pushes the current snapshot (e.g. on dashboard refresh / sign-in).
  Future<void> syncNow() async {
    final push = _push;
    if (push == null) return;
    try {
      final merged = await push(_snapshot());
      if (merged != null) _adopt(merged);
    } catch (_) {
      // Offline: the next change or syncNow retries.
    }
  }
}
