import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../../core/db/settings_store.dart';
import '../../core/providers.dart';
import '../../l10n/strings.dart';
import '../../l10n/s_sales.dart';

/// Opération à envoyer : création d'article, photo, vente ou paiement (03 Réseau).
class PendingOp {
  const PendingOp({
    required this.id,
    required this.kind,
    required this.path,
    this.body = const {},
    this.file,
    this.label = '',
    this.status = 'pending',
    this.error,
    this.errorCode,
    this.errorData,
    required this.createdAt,
  });

  factory PendingOp.fromJson(Map<String, dynamic> j) => PendingOp(
    id: j['id'] as String,
    kind: j['kind'] as String,
    path: j['path'] as String,
    body: Map<String, dynamic>.from((j['body'] as Map?) ?? const {}),
    file: j['file'] as String?,
    label: (j['label'] as String?) ?? '',
    status: (j['status'] as String?) ?? 'pending',
    error: j['error'] as String?,
    errorCode: j['error_code'] as String?,
    errorData: j['error_data'] as Map<String, dynamic>?,
    createdAt: DateTime.tryParse('${j['created_at']}') ?? DateTime.now(),
  );

  /// product | photo | sale | payment
  final String kind;
  final String id;
  final String path;
  final Map<String, dynamic> body;

  /// Fichier local (photo).
  final String? file;
  final String label;

  /// pending | refused
  final String status;
  final String? error;
  final String? errorCode;
  final Map<String, dynamic>? errorData;
  final DateTime createdAt;

  bool get refused => status == 'refused';

  PendingOp refuse(ApiException e) => PendingOp(
    id: id,
    kind: kind,
    path: path,
    body: body,
    file: file,
    label: label,
    status: 'refused',
    error: e.message ?? S.current.refused,
    errorCode: e.code,
    errorData: e.data,
    createdAt: createdAt,
  );

  ApiException toException() =>
      ApiException(status: 422, code: errorCode, message: error, data: errorData);

  Map<String, dynamic> toJson() => {
    'id': id,
    'kind': kind,
    'path': path,
    'body': body,
    'file': file,
    'label': label,
    'status': status,
    'error': error,
    'error_code': errorCode,
    'error_data': errorData,
    'created_at': createdAt.toIso8601String(),
  };
}

/// Résultat d'un envoi immédiat.
sealed class SendResult {
  const SendResult();
}

class Sent extends SendResult {
  const Sent(this.response);
  final Map<String, dynamic> response;
}

/// Pas de réseau (ou serveur indisponible) : gardée dans la file, renvoyée plus tard.
class Queued extends SendResult {
  const Queued();
}

class Refused extends SendResult {
  const Refused(this.error);
  final ApiException error;
}

/// File "En attente d'envoi" : gardée sur le téléphone, envoyée dans l'ordre, UUID = clé d'idempotence.
class SaleQueue extends Notifier<List<PendingOp>> {
  static const key = 'pending_ops';

  late final Future<void> _loaded = _load();
  bool _flushing = false;
  final _responses = <String, Map<String, dynamic>>{};

  @override
  List<PendingOp> build() {
    Future.microtask(() => _loaded);
    return const [];
  }

  SettingsStore get _settings => ref.read(settingsStoreProvider);
  ApiClient get _api => ref.read(apiClientProvider);

  Future<void> _load() async {
    final raw = await _settings.get(key);
    if (raw == null || raw.isEmpty) return;
    try {
      state = [
        for (final o in jsonDecode(raw) as List)
          PendingOp.fromJson(Map<String, dynamic>.from(o as Map)),
      ];
    } catch (_) {
      state = const [];
    }
  }

  Future<void> _save() =>
      _settings.set(key, jsonEncode([for (final o in state) o.toJson()]));

  int get pendingCount => state.where((o) => !o.refused).length;

  Future<void> add(PendingOp op) async {
    await _loaded;
    if (state.any((o) => o.id == op.id)) return;
    state = [...state, op];
    await _save();
  }

  Future<void> remove(String id) async {
    await _loaded;
    state = state.where((o) => o.id != id).toList();
    await _save();
  }

  /// Ajoute puis envoie tout de suite (et ce qui attendait avant).
  Future<SendResult> sendNow(PendingOp op) async {
    await add(op);
    await flush();
    final response = _responses.remove(op.id);
    if (response != null) return Sent(response);
    final left = state.where((o) => o.id == op.id).firstOrNull;
    if (left != null && left.refused) {
      await remove(op.id);
      return Refused(left.toException());
    }
    return const Queued();
  }

  /// Envoie dans l'ordre. S'arrête au premier souci de réseau ; un refus du serveur marque l'opération.
  Future<void> flush() async {
    await _loaded;
    if (_flushing) return;
    _flushing = true;
    try {
      for (final op in [...state]) {
        if (op.refused) continue;
        try {
          final r = await _send(op);
          _responses[op.id] = r;
          state = state.where((o) => o.id != op.id).toList();
          await _save();
        } on ApiException catch (e) {
          final retryLater =
              e.isNetwork ||
              (e.status ?? 0) >= 500 ||
              e.status == 429 ||
              e.status == 401;
          if (retryLater) break;
          state = [for (final o in state) o.id == op.id ? o.refuse(e) : o];
          await _save();
        }
      }
    } finally {
      _flushing = false;
    }
  }

  Future<Map<String, dynamic>> _send(PendingOp op) async {
    if (op.kind == 'photo') {
      final f = op.file;
      // Photo effacée du téléphone : rien à envoyer.
      if (f == null || !File(f).existsSync()) return const {};
      return _api.upload(op.path, field: 'photo', filePath: f);
    }
    return _api.post(op.path, op.body);
  }
}

final saleQueueProvider = NotifierProvider<SaleQueue, List<PendingOp>>(
  SaleQueue.new,
);
