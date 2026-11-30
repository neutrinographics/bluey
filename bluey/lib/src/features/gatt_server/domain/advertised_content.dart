import 'dart:collection';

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
      manufacturerData: manufacturerData,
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

bool _sameInOrder(List<UUID> a, List<UUID> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
