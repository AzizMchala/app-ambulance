import 'package:flutter/material.dart';

import '../widgets/emergency_history_tab.dart';

/// Page dédiée à l'historique des triages vocaux IA, ouverte depuis l'onglet SOS.
class VoiceTriageHistoryScreen extends StatelessWidget {
  const VoiceTriageHistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Historique des vocales')),
      body: const SafeArea(child: EmergencyHistoryTab()),
    );
  }
}
