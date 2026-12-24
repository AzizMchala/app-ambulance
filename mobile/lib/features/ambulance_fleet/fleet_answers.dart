import 'dart:math';
import 'coverage.dart';
import 'regions.dart';
import 'repository.dart';

// Nearest example classifier over character trigrams. Only intent is inferred.
// Counts and vehicle states always come from the current authorized snapshot.
const _examples = {
  'ready':
      'disponible|disponibles|ambulance libre|dispo|quelles ambulances sont disponibles|fama ambulance|fama karhba|9adech men ambulance|chkon disponible|متوفر|متوفرة|فما اسعاف|قداش من امبولانس|جاهزة|available',
  'busy':
      'missions|en mission|affectée|en route|occupée|en intervention|fi mission|مهمة|في مهمة|مهمات|مشغولة',
  'staff':
      'sans agent|sans ambulancier|pas de chauffeur|من غير عون|بلاش عون|sans equipe',
  'repair': 'maintenance|en panne|atelier|معطلة|صيانة',
  'down': 'hors service|خارج الخدمة',
  'all':
      'bilan|résumé|flotte|toutes les ambulances|total|combien de véhicules|الكل|ملخص',
  'coverage':
      'sans couverture|zones non couvertes|وين مافماش|sans ambulance|gouvernorats sans ambulance|ولايات بلا اسعاف',
};
const _arabic = [
  'اريانة',
  'بن عروس',
  'بنزرت',
  'باجة',
  'قابس',
  'قفصة',
  'جندوبة',
  'القيروان',
  'القصرين',
  'قبلي',
  'الكاف',
  'المهدية',
  'منوبة',
  'المنستير',
  'مدنين',
  'نابل',
  'صفاقس',
  'سيدي بوزيد',
  'سليانة',
  'سوسة',
  'تطاوين',
  'توزر',
  'تونس',
  'زغوان',
];
String _clean(String s) => s
    .toLowerCase()
    .replaceAll(RegExp('[éèêë]'), 'e')
    .replaceAll(RegExp('[àâ]'), 'a')
    .replaceAll(RegExp('[أإآ]'), 'ا')
    .replaceAll(RegExp('[^a-z0-9ء-ي]+'), ' ')
    .trim();

Set<String> _grams(String text) {
  final s = ' $text ';
  return {for (int i = 0; i + 3 <= s.length; i++) s.substring(i, i + 3)};
}

final _samples = [
  for (final e in _examples.entries)
    for (final text in e.value.split('|')) (e.key, _grams(_clean(text))),
];
String? _intent(String q) {
  final input = _grams(q);
  double best = .46;
  String? result;
  for (final (key, grams) in _samples) {
    final score =
        input.intersection(grams).length /
        sqrt(max(1, input.length * grams.length));
    if (score > best) {
      result = key;
      best = score;
    }
  }
  return result;
}

const helpText =
    'Je peux vérifier les disponibilités et les missions. Essayez « Fama ambulance fi Bizerte ? » ou une immatriculation.';
String fleetAnswer(String question, Item snapshot) {
  final fleet = snapshot.rows('vehicles');
  final q = _clean(question);
  bool has(String s) => ' $q '.contains(' $s ');
  if (q.isEmpty) return helpText;
  if ([
    'envoyer',
    'envoie',
    'reserver',
    'affecter',
    'supprimer',
    'annuler',
    'ابعت',
    'ابعث',
    'eb3ath',
    'بعث',
  ].any(has)) {
    return 'Je consulte la flotte uniquement. Aucune ambulance envoyée et aucune mission modifiée.';
  }
  if ([
    'proche',
    'nearest',
    'اقرب',
    'a9reb',
    'gps',
    'distance',
    'arrive',
    'temps',
  ].any(has)) {
    return 'Je connais le secteur de rattachement, sans position GPS en direct ni délai d’arrivée.';
  }
  final areas = <String>{};
  var request = q;
  for (final (i, name) in governorates.indexed) {
    final ar = _arabic[i];
    final latin = _clean(name);
    if ([
      latin,
      ar,
      'ب$ar',
      'في$ar',
      if (ar.startsWith('ال')) ar.substring(2),
      if (name == 'Le Kef') 'kef',
      if (name == 'Bizerte') 'banzart',
      if (name == 'Jendouba') 'jandouba',
    ].any(has)) {
      areas.add(name);
    }
  }
  final scoped = fleet
      .where((v) => areas.isEmpty || areas.contains(v['governorate']))
      .toList();
  final named = scoped
      .where(
        (v) => ['plate_number', 'label'].any((k) {
          final s = _clean(v[k]?.toString() ?? '');
          return s.isNotEmpty &&
              (s == q ||
                  (s.length >= 3 &&
                      has(s) &&
                      !governorates.any((g) => _clean(g) == s)));
        }),
      )
      .toList();
  final scope = areas.isEmpty ? 'Flotte visible' : areas.join(' · ');
  for (final area in areas) {
    request = request
        .replaceAll(_clean(area), '')
        .replaceAll(_arabic[governorates.indexOf(area)], '');
  }
  final intent = _intent(request.trim());
  final arabic = RegExp('[ء-ي]').hasMatch(q);
  if (areas.isEmpty &&
      named.isEmpty &&
      RegExp(r'\b(fi|a|dans|sur) [a-z0-9]+$').hasMatch(q) &&
      !has('en mission')) {
    return 'Précisez le gouvernorat, par exemple Bizerte ou Jendouba.';
  }
  if (intent == 'coverage' && snapshot['dispatcher'] == true) {
    final counts = coverage(fleet);
    final missing = counts.keys
        .where((k) => (areas.isEmpty || areas.contains(k)) && counts[k] == 0)
        .toList();
    return missing.isEmpty
        ? 'Tous les secteurs demandés sont couverts.'
        : 'Sans ambulance disponible · ${missing.join(', ')}';
  }
  String kind(Item v) => ready(v)
      ? 'ready'
      : v['status'] == 'ASSIGNED'
      ? 'busy'
      : v['status'] == 'AVAILABLE'
      ? 'staff'
      : v['status'] == 'MAINTENANCE'
      ? 'repair'
      : 'down';
  const fr = {
    'ready': 'Disponible',
    'busy': 'En mission',
    'staff': 'Départ bloqué',
    'repair': 'En maintenance',
    'down': 'Hors service',
    'all': 'Total',
  };
  const ar = {
    'ready': 'متوفرة',
    'busy': 'في مهمة',
    'staff': 'من غير عون',
    'repair': 'في الصيانة',
    'down': 'خارج الخدمة',
    'all': 'المجموع',
  };
  final labels = arabic ? ar : fr;
  String line(Item v) {
    final m = snapshot
        .rows('missions')
        .where((m) => m['ambulance_id'] == v['id'] && m['active_flag'] != null)
        .firstOrNull;
    final stage = m == null
        ? ''
        : ' · SOS · ${states[m['status']] ?? m['status']}';
    return "${v['label']} (${v['plate_number']}) · ${v['governorate'] ?? '—'} · ${labels[kind(v)]}$stage";
  }

  if (named.isNotEmpty) return named.map(line).join('\n');
  if (intent == null && areas.isEmpty) return helpText;
  final mode = intent ?? 'ready';
  if (!labels.containsKey(mode)) return helpText;
  if (mode == 'all') {
    return '$scope · ${scoped.length}\n${['ready', 'busy', 'staff', 'repair', 'down'].map((s) => "${labels[s]} · ${scoped.where((v) => kind(v) == s).length}").join('\n')}';
  }
  final matches = scoped.where((v) => kind(v) == mode).toList();
  return [
    '$scope · ${labels[mode]} · ${matches.length}',
    ...matches.take(6).map(line),
    if (matches.length > 6)
      'Affichage des 6 premiers véhicules. Précisez la région.',
  ].join('\n');
}
