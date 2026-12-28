import 'package:doorbell_companion/l10n/app_localizations.dart';
import 'package:doorbell_companion/main.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<Map<String, Object>> showSettings(WidgetTester tester, Map<String, Object> status, List<String> calls) async {
    const channel = MethodChannel('doorbell_companion');
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call.method);
      if (call.method == 'setVideoQuality') status['videoQuality'] = call.arguments['quality'] as String;
      return status;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    final controller = DoorbellCompanionController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: SettingsScreen(controller: controller),
      ),
    );
    await tester.pumpAndSettle();
    return status;
  }

  testWidgets('Video quality only shows when a doorbell has more than one stream', (tester) async {
    await showSettings(tester, {'haConnected': true}, []);
    expect(find.text('Video quality'), findsNothing);
  });

  testWidgets('Video quality defaults to automatic and saves the chosen stream', (tester) async {
    final calls = <String>[];
    final status = await showSettings(tester, {'haConnected': true, 'hasStreamChoice': true}, calls);
    final tile = find.widgetWithText(ListTile, 'Video quality');
    await tester.scrollUntilVisible(tile, 200, scrollable: find.byType(Scrollable).first);
    expect(find.descendant(of: tile, matching: find.text('Automatic')), findsOneWidget);

    await tester.tap(tile);
    await tester.pumpAndSettle();
    expect(find.text('Opens the light and the sharp stream together, shows the first that plays and switches to the sharp one as soon as it does.'),
        findsOneWidget);
    await tester.tap(find.text('Always the lightest'));
    await tester.pumpAndSettle();
    expect(status['videoQuality'], 'light');
    expect(find.descendant(of: tile, matching: find.text('Always the lightest')), findsOneWidget);

    // Picking the current choice again saves nothing.
    await tester.tap(tile);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(RadioListTile<String>, 'Always the lightest'));
    await tester.pumpAndSettle();
    expect(calls, ['getStatus', 'setVideoQuality']);
  });
}
