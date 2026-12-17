import 'dart:convert';

import 'package:flutter/services.dart';

import '../../../core/data/firestore_helpers.dart';
import '../models/guest_demo_data.dart';

abstract class GuestDemoRepository {
  Future<GuestDemoData> getDemoData();
}

class AssetGuestDemoRepository implements GuestDemoRepository {
  AssetGuestDemoRepository({
    AssetBundle? bundle,
    this.assetPath = 'assets/data/guest_demo_data.json',
  }) : _bundle = bundle ?? rootBundle;

  final AssetBundle _bundle;
  final String assetPath;

  GuestDemoData? _cached;

  @override
  Future<GuestDemoData> getDemoData() async {
    if (_cached != null) return _cached!;
    try {
      final raw = await _bundle.loadString(assetPath);
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      _cached = GuestDemoData.fromJson(decoded);
      return _cached!;
    } catch (e) {
      throw RepositoryErrorMapper.map(e);
    }
  }
}
