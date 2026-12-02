import 'dart:collection';
import 'dart:convert';

import 'package:uuid/uuid.dart';

import '../db/settings_store.dart';

/// Envoi d'un lot de rapports au serveur (POST /client-errors).
typedef ErrorSender = Future<void> Function(Map<String, dynamic> body);

/// Contexte joint à chaque envoi : version, plateforme, langue, téléphone.
typedef ReportContext = Future<Map<String, String?>> Function();

/// Erreurs vues sur le téléphone, envoyées au serveur (/admin > Erreurs de l'app).
///
/// Les rapports sont gardés sur le téléphone tant que l'envoi échoue (pas de réseau) et partent au
/// prochain [flush]. Chacun porte un id : un lot renvoyé deux fois n'est compté qu'une fois.
/// Jamais de montant ni de nom de client : message, pile d'appels, écran et derniers écrans visités.
class ErrorReporter {
  ErrorReporter({
    required this.send,
    required this.settings,
    required this.context,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  static const pendingKey = 'pending_client_errors';
  static const maxPending = 50;
  static const maxCrumbs = 15;
  static const batchSize = 20;

  final ErrorSender send;
  final SettingsStore settings;
  final ReportContext context;
  final DateTime Function() _clock;

  final _crumbs = ListQueue<String>();
  final _recent = <String, DateTime>{};
  String? _screen;
  bool _flushing = false;

  String? get screen => _screen;
  List<String> get breadcrumbs => List.unmodifiable(_crumbs);

  /// Trace courte de ce que faisait l'utilisateur (« écran /sales/new », « vente en attente »...).
  void crumb(String text) {
    _crumbs.addLast(text.length > 120 ? text.substring(0, 120) : text);
    while (_crumbs.length > maxCrumbs) {
      _crumbs.removeFirst();
    }
  }

  /// Écran affiché, sous forme de modèle de route (/sales/:id) : jamais d'identifiant.
  void setScreen(String route) {
    if (route == _screen) return;
    _screen = route;
    crumb('screen $route');
  }

  /// Note une erreur, puis tente l'envoi. Ne lève jamais d'exception.
  Future<void> record(
    String kind,
    Object error,
    StackTrace? stack, {
    String? requestId,
  }) async {
    try {
      final message = _limit(error.toString(), 500);
      final stackText = stack == null ? null : _limit(stack.toString(), 8000);
      // Une même erreur répétée à chaque image (erreur d'affichage) n'est envoyée qu'une fois par minute.
      final key = '$kind|$message|${stackText?.split('\n').first}';
      final now = _clock();
      final last = _recent[key];
      if (last != null && now.difference(last).inSeconds < 60) return;
      _recent[key] = now;

      final pending = await _pending();
      pending.add({
        'id': const Uuid().v4(),
        'kind': kind,
        'message': message,
        'stack': ?stackText,
        'screen': ?_screen,
        'breadcrumbs': breadcrumbs,
        'request_id': ?requestId,
        'occurred_at': now.toUtc().toIso8601String(),
      });
      // Téléphone longtemps hors ligne : on garde les plus récents.
      while (pending.length > maxPending) {
        pending.removeAt(0);
      }
      await _save(pending);
      await flush();
    } catch (_) {
      // Le rapporteur ne doit jamais provoquer d'erreur à son tour.
    }
  }

  /// Envoie les rapports en attente, par lots ; garde ceux qui n'ont pas pu partir.
  Future<void> flush() async {
    if (_flushing) return;
    _flushing = true;
    try {
      var pending = await _pending();
      while (pending.isNotEmpty) {
        final batch = pending.take(batchSize).toList();
        final ctx = await context();
        await send({
          'errors': batch,
          for (final e in ctx.entries)
            if (e.value != null) e.key: e.value,
        });
        // Relu après l'envoi : une erreur notée pendant l'envoi n'est pas perdue.
        final sent = batch.map((e) => e['id']).toSet();
        pending = (await _pending())
            .where((e) => !sent.contains(e['id']))
            .toList();
        await _save(pending);
      }
    } catch (_) {
      // Pas de réseau ou serveur indisponible : nouvel essai au prochain flush.
    } finally {
      _flushing = false;
    }
  }

  Future<List<Map<String, dynamic>>> _pending() async {
    final raw = await settings.get(pendingKey);
    if (raw == null || raw.isEmpty) return [];
    try {
      return (jsonDecode(raw) as List)
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> _save(List<Map<String, dynamic>> pending) =>
      settings.set(pendingKey, pending.isEmpty ? null : jsonEncode(pending));

  static String _limit(String s, int max) =>
      s.length > max ? s.substring(0, max) : s;
}
