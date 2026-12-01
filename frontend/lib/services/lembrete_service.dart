import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tz_dados;
import 'package:timezone/timezone.dart' as tz;
import 'package:ringolingo/l10n/l10n.dart';

/// Lembrete diário (19h) para não perder a sequência de dias.
///
/// É uma notificação local: o próprio celular agenda, sem servidor. Ficam
/// agendados os próximos 3 dias; sempre que a pessoa pratica, eles são
/// refeitos pulando o dia de hoje — assim só é lembrado quem ainda não
/// praticou, e quem sumir recebe no máximo 3 lembretes.
class LembreteService {
  LembreteService._();

  static const _horario = 19;
  static const _ids = [1001, 1002, 1003];
  static const _chaveAtivo = 'lembrete_ativo';
  static const _chaveUltimoDia = 'ultimo_dia_pratica';
  static const _chavePermissaoPedida = 'lembrete_permissao_pedida';

  static final _plugin = FlutterLocalNotificationsPlugin();
  static bool _iniciado = false;

  /// Só celulares (no navegador/desktop não faz nada).
  static bool get _suportado =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  static Future<bool> _iniciar() async {
    if (!_suportado) return false;
    if (_iniciado) return true;
    try {
      tz_dados.initializeTimeZones();
      final fuso = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(fuso.identifier));
    } catch (_) {
      tz.setLocalLocation(tz.getLocation('America/Sao_Paulo'));
    }
    try {
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
          iOS: DarwinInitializationSettings(
            requestAlertPermission: false,
            requestBadgePermission: false,
            requestSoundPermission: false,
          ),
        ),
      );
    } catch (e) {
      // Sem o plugin (ex.: testes ou aparelho sem suporte): sem lembrete,
      // mas nada de derrubar a tela.
      debugPrint('[lembrete] indisponível: $e');
      return false;
    }
    _iniciado = true;
    return true;
  }

  static Future<bool> ativo() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_chaveAtivo) ?? true;
  }

  static Future<void> definirAtivo(bool valor, {required int streak}) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_chaveAtivo, valor);
    if (valor) {
      await _pedirPermissao(forcar: true);
      await reagendar(streak: streak);
    } else {
      await cancelar();
    }
  }

  /// Chamado depois de a pessoa mandar uma mensagem.
  static Future<void> marcarPraticaDeHoje({required int streak}) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_chaveUltimoDia, _hojeComoTexto());
    await reagendar(streak: streak);
  }

  /// Chamado ao abrir a home (e após praticar). Pede a permissão uma vez.
  static Future<void> reagendar({required int streak}) async {
    if (!await _iniciar()) return;
    if (!await ativo()) {
      await cancelar();
      return;
    }
    await _pedirPermissao();

    final prefs = await SharedPreferences.getInstance();
    final praticouHoje = prefs.getString(_chaveUltimoDia) == _hojeComoTexto();

    await cancelar();
    final agora = tz.TZDateTime.now(tz.local);
    var dia = tz.TZDateTime(tz.local, agora.year, agora.month, agora.day, _horario);
    if (praticouHoje || !dia.isAfter(agora)) dia = dia.add(const Duration(days: 1));

    for (var i = 0; i < _ids.length; i++) {
      final quando = dia.add(Duration(days: i));
      // Se pular dias, a sequência zera: a mensagem dos dias seguintes muda.
      final sequenciaViva = streak > 0 && i == 0;
      final t = Textos.atual;
      try {
        await _plugin.zonedSchedule(
          id: _ids[i],
          title: sequenciaViva
              ? (streak == 1
                    ? t.lembreteTituloSequenciaUm
                    : t.lembreteTituloSequencia('$streak'))
              : t.lembreteTituloGenerico(t.idiomaPraticado),
          body: sequenciaViva
              ? t.lembreteCorpoSequencia
              : t.lembreteCorpoGenerico,
          scheduledDate: quando,
          notificationDetails: NotificationDetails(
            android: AndroidNotificationDetails(
              'lembrete_diario',
              t.lembreteCanalNome,
              channelDescription: t.lembreteCanalDescricao,
              importance: Importance.defaultImportance,
              priority: Priority.defaultPriority,
            ),
            iOS: DarwinNotificationDetails(),
          ),
          // Sem horário exato: não precisa da permissão de "alarmes exatos".
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        );
      } catch (e) {
        debugPrint('[lembrete] não foi possível agendar: $e');
      }
    }
  }

  static Future<void> cancelar() async {
    if (!await _iniciar()) return;
    for (final id in _ids) {
      await _plugin.cancel(id: id);
    }
  }

  static Future<void> _pedirPermissao({bool forcar = false}) async {
    final prefs = await SharedPreferences.getInstance();
    if (!forcar && (prefs.getBool(_chavePermissaoPedida) ?? false)) return;
    await prefs.setBool(_chavePermissaoPedida, true);
    await _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.requestNotificationsPermission();
    await _plugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >()
        ?.requestPermissions(alert: true, badge: true, sound: true);
  }

  static String _hojeComoTexto() {
    final h = DateTime.now();
    return '${h.year}-${h.month}-${h.day}';
  }
}
