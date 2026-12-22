// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Spanish Castilian (`es`).
class AppLocalizationsEs extends AppLocalizations {
  AppLocalizationsEs([String locale = 'es']) : super(locale);

  @override
  String get connectionFailed => 'Error de conexión';

  @override
  String get signingIn => 'Iniciando sesión en Home Assistant…';

  @override
  String get invalidUrl => 'URL no válida';

  @override
  String get couldNotUpdateDoorbell => 'No se pudo actualizar el timbre';

  @override
  String get couldNotSaveActionSettings =>
      'No se pudieron guardar los ajustes de las acciones';

  @override
  String get couldNotUpdateActions => 'No se pudieron actualizar las acciones';

  @override
  String get couldNotUpdateVideoSettings =>
      'No se pudieron actualizar los ajustes de vídeo';

  @override
  String get couldNotRefreshDoorbells =>
      'No se pudieron actualizar los timbres';

  @override
  String get couldNotDisconnect => 'No se pudo desconectar';

  @override
  String get couldNotOpenCamera => 'No se pudo abrir la cámara';

  @override
  String get couldNotSendTestRing => 'No se pudo enviar el timbre de prueba';

  @override
  String get refreshPreviews => 'Actualizar vistas previas';

  @override
  String get doorbells => 'Timbres';

  @override
  String get settings => 'Ajustes';

  @override
  String get cancel => 'Cancelar';

  @override
  String get connectIntro =>
      'Conecta Home Assistant para recibir llamadas con vídeo en directo cuando alguien llame.';

  @override
  String get couldNotConnect => 'No se pudo conectar';

  @override
  String get onYourNetwork => 'En tu red';

  @override
  String get lookingForHomeAssistant => 'Buscando Home Assistant…';

  @override
  String get notAtHome => '¿No estás en casa? Introduce tu URL abajo.';

  @override
  String get enterUrl => 'Introduce una URL';

  @override
  String get signIn => 'Iniciar sesión';

  @override
  String get settingUpCalls => 'Configurando las llamadas…';

  @override
  String get callsPaused => 'Llamadas en pausa';

  @override
  String get allowNotifications => 'Permitir notificaciones';

  @override
  String get allowNotificationsMessage =>
      'Necesario para que este teléfono suene cuando alguien está en la puerta.';

  @override
  String get seeWhoIsAtTheDoor => 'Mira quién está en la puerta';

  @override
  String get snapshotPermissionMessage =>
      'Permite las notificaciones para recibir una imagen de la cámara cuando suene el timbre.';

  @override
  String get allowFullScreenCalls => 'Permitir llamadas a pantalla completa';

  @override
  String get fullScreenMessage =>
      'Necesario para mostrar la llamada sobre la pantalla de bloqueo.';

  @override
  String get callRegistrationFailed => 'Error al registrarse para llamadas';

  @override
  String get registeringForCalls => 'Registrándose para llamadas…';

  @override
  String get waitingForPush => 'Esperando el registro de notificaciones push.';

  @override
  String get noDoorbellsFound => 'No se encontraron timbres';

  @override
  String get noDoorbellsOn => 'Ningún timbre activado';

  @override
  String get pullToSearchAgain =>
      'Desliza hacia abajo para buscar de nuevo en Home Assistant';

  @override
  String get turnOneOn => 'Activa uno en Ajustes para probarlo aquí';

  @override
  String get viewLive => 'Ver en directo';

  @override
  String get testRing => 'Timbre de prueba';

  @override
  String get sending => 'Enviando…';

  @override
  String get loadingPreview => 'Cargando vista previa…';

  @override
  String get previewUnavailable => 'Vista previa no disponible';

  @override
  String get defaultIcon => 'Predeterminado';

  @override
  String get save => 'Guardar';

  @override
  String get searchActions => 'Buscar nombre o ID de entidad';

  @override
  String get noActionEntities =>
      'No se encontraron entidades de cerradura, cubierta, luz, interruptor, botón, script o automatización en Home Assistant. Desliza hacia abajo en la pantalla principal para actualizar.';

  @override
  String get noMatchingEntities => 'Ninguna entidad coincide';

  @override
  String get onAllDoorbells => 'En todos los timbres';

  @override
  String get notFoundInHa => 'No encontrada en Home Assistant';

  @override
  String get additionalCallActions => 'Más acciones de llamada';

  @override
  String get chooseIcon => 'Elegir icono';

  @override
  String get enableOrDisable => 'Activar o desactivar';

  @override
  String get notFoundInHaInline => 'no encontrada en Home Assistant';

  @override
  String get alsoOnAllDoorbells => 'también en todos los timbres';

  @override
  String get allowOnLockScreen => 'Permitir en la pantalla de bloqueo';

  @override
  String get allowOnLockScreenSubtitle =>
      'Si no, primero hay que desbloquear el teléfono. Se aplica a todos los timbres.';

  @override
  String get addAction => 'Añadir acción';

  @override
  String get disconnectTitle => '¿Desconectar Home Assistant?';

  @override
  String get disconnectMessage =>
      'Esto elimina de Home Assistant las suscripciones a timbres y el registro de Mobile App de este teléfono, y revoca su sesión. La automatización compartida sigue activa para los demás teléfonos.';

  @override
  String get disconnect => 'Desconectar';

  @override
  String get cleanupFailedTitle => 'No se pudo limpiar Home Assistant';

  @override
  String get disconnectThisPhone => 'Desconectar este teléfono';

  @override
  String get syncWithHa => 'Sincronizar con Home Assistant';

  @override
  String get doorbellsSynced => 'Timbres sincronizados con Home Assistant';

  @override
  String get tapRefreshToScan =>
      'Toca actualizar para buscar de nuevo en Home Assistant';

  @override
  String get chooseDoorbells => 'Elige qué timbres hacen sonar este teléfono.';

  @override
  String get actionsForAllDoorbells => 'Acciones para todos los timbres';

  @override
  String get allDoorbells => 'Todos los timbres';

  @override
  String get tapDoorbellToEdit =>
      'Toca un timbre para editar sus acciones de llamada.';

  @override
  String get followMotion => 'Seguir el movimiento';

  @override
  String get followMotionSubtitle =>
      'Mantiene a la vista el movimiento cercano cuando el vídeo llena la pantalla.';

  @override
  String get ringtone => 'Tono';

  @override
  String get ringtoneHelp =>
      'Abre los ajustes de Android. Cambia Sonido para elegir el tono, o elige Silencio para que solo vibre.';

  @override
  String get notifications => 'Notificaciones';

  @override
  String get fullScreenLockScreenCalls =>
      'Llamadas a pantalla completa en la pantalla de bloqueo';

  @override
  String get snapshotNotifications => 'Notificaciones con imagen';

  @override
  String get microphoneForTalkback => 'Micrófono para hablar';

  @override
  String get connectedTo => 'Conectado a';

  @override
  String get openHomeAssistant => 'Abrir Home Assistant';

  @override
  String get disconnecting => 'Desconectando…';

  @override
  String get allowed => 'Permitido';

  @override
  String get notAllowed => 'No permitido · toca para permitir';

  @override
  String ringIn(int seconds) {
    return 'Suena en $seconds s';
  }

  @override
  String previewUpdatedAt(String time) {
    return 'Actualizada a las $time';
  }

  @override
  String previewRefreshFailed(String time) {
    return 'Error al actualizar · Última actualización a las $time';
  }

  @override
  String iconFor(String name) {
    return 'Icono para $name';
  }

  @override
  String actionsFor(String name) {
    return 'Acciones para $name';
  }

  @override
  String selectedCount(int count) {
    return 'Seleccionadas ($count)';
  }

  @override
  String cleanupFailedMessage(String error) {
    return '$error\n\nAún puedes desconectar este teléfono localmente. Si Home Assistant sigue funcionando, elimina allí la integración Mobile App de este teléfono.';
  }

  @override
  String ringThisPhoneFor(String name) {
    return 'Hacer sonar este teléfono para $name';
  }
}
