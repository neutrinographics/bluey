import 'dart:collection';
import 'dart:typed_data';

import 'package:meta/meta.dart';

import '../../../shared/domain/manufacturer_data.dart';
import '../../../shared/domain/uuid.dart';

/// What this device puts on the air while it advertises.
@immutable
final class AdvertisedContent {
  /// [supplementaryServices] never repeats a listed service: a repeated one
  /// is dropped here, so whoever places the services on the air never sends
  /// one twice.
  factory AdvertisedContent({
    String? name,
    Iterable<UUID> services = const [],
    Iterable<UUID> supplementaryServices = const [],
    ManufacturerData? manufacturerData,
  }) {
    final listed = LinkedHashSet<UUID>.of(services);
    return AdvertisedContent._(
      name: name,
      services: List.unmodifiable(listed),
      supplementaryServices: Set.unmodifiable(
        supplementaryServices.where((service) => !listed.contains(service)),
      ),
      manufacturerData: _snapshotOf(manufacturerData),
    );
  }

  const AdvertisedContent._({
    required this.name,
    required this.services,
    required this.supplementaryServices,
    required this.manufacturerData,
  });

  final String? name;

  /// In the order given, each once: the order is what a scanner reads.
  final List<UUID> services;

  /// Services a scan for them must find, which need not sit in the primary
  /// packet.
  final Set<UUID> supplementaryServices;

  final ManufacturerData? manufacturerData;

  @override
  bool operator ==(Object other) =>
      other is AdvertisedContent &&
      other.name == name &&
      _sameInOrder(other.services, services) &&
      other.supplementaryServices.length == supplementaryServices.length &&
      other.supplementaryServices.containsAll(supplementaryServices) &&
      other.manufacturerData == manufacturerData;

  @override
  int get hashCode => Object.hash(
    name,
    Object.hashAll(services),
    Object.hashAllUnordered(supplementaryServices),
    manufacturerData,
  );
}

/// A copy no caller can write to, since an app may reuse the bytes it once
/// gave: compared with what the radio already advertises, a later write to
/// them would otherwise read as the same content and restart nothing.
ManufacturerData? _snapshotOf(ManufacturerData? given) => switch (given) {
  null => null,
  ManufacturerData(:final companyId, :final data) => ManufacturerData(
    companyId,
    Uint8List.fromList(data).asUnmodifiableView(),
  ),
};

bool _sameInOrder(List<UUID> a, List<UUID> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
