/// The user's country and city, typed in by them and kept on this phone. The
/// assistant and the tips use it. No GPS or location permission is involved.
library;

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class Place {
  final String country;
  final String state;
  final String city;
  const Place(this.country, {this.state = '', this.city = ''});

  bool get inIndia => country.trim().toLowerCase() == 'india';

  bool get complete => state.isNotEmpty && city.isNotEmpty;

  @override
  String toString() =>
      [city, state, country].where((part) => part.isNotEmpty).join(', ');
}

final ValueNotifier<Place?> place = ValueNotifier(null);

String? get _uid => FirebaseAuth.instance.currentUser?.uid;

Future<void> loadPlace() async {
  final prefs = await SharedPreferences.getInstance();
  final country = prefs.getString('country_$_uid');
  place.value = country == null
      ? null
      : Place(
          country,
          state: prefs.getString('state_$_uid') ?? '',
          city: prefs.getString('city_$_uid') ?? '',
        );
}

Future<void> askPlace(BuildContext context) async {
  final country = TextEditingController(text: place.value?.country ?? '');
  final state = TextEditingController(text: place.value?.state ?? '');
  final city = TextEditingController(text: place.value?.city ?? '');
  final saved = await showDialog<Place>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Where do you live?'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Tips and the assistant use this to suit your area. '
              'It stays on this phone and is sent to the AI when you chat.',
            ),
            const SizedBox(height: 16),
            TextField(
              controller: country,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Country'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: state,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'State or region'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: city,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'City'),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Not now'),
        ),
        ElevatedButton(
          onPressed: () {
            if (country.text.trim().isEmpty) return;
            Navigator.pop(
              context,
              Place(
                country.text.trim(),
                state: state.text.trim(),
                city: city.text.trim(),
              ),
            );
          },
          child: const Text('Save'),
        ),
      ],
    ),
  );
  if (saved == null) return;
  final prefs = await SharedPreferences.getInstance();
  await prefs.setString('country_$_uid', saved.country);
  await prefs.setString('state_$_uid', saved.state);
  await prefs.setString('city_$_uid', saved.city);
  place.value = saved;
}
